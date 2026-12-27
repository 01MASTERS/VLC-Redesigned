/*****************************************************************************
 * Copyright (C) 2026 VLC authors and VideoLAN
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * ( at your option ) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston MA 02110-1301, USA.
 *****************************************************************************/

#include "redesign_controller.hpp"

#include "dialogs/dialogs_provider.hpp"
#include "dialogs/extensions/extensions_manager.hpp"
#include "dialogs/toolbar/controlbar_profile_model.hpp"
#include "maininterface/mainctx.hpp"
#include "maininterface/mainctx_submodels.hpp"
#include "player/player_controller.hpp"
#include "playlist/playlist_controller.hpp"
#include "util/color_scheme_model.hpp"
#include "util/vlchotkeyconverter.hpp"

#include "../../../audio_filter/equalizer_presets.h"

#include <vlc_actions.h>
#include <vlc_aout.h>
#include <vlc_configuration.h>
#include <vlc_interrupt.h>
#include <vlc_media_library.h>
#include <vlc_modules.h>
#include <vlc_player.h>
#include <vlc_plugin.h>
#include <vlc_preparser.h>
#include <vlc_stream.h>
#include <vlc_url.h>
#include <vlc_vout.h>

#undef getSettings
#define getSettings() (m_intf->mainSettings)

#include <QApplication>
#include <QDesktopServices>
#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QFileDialog>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QKeyEvent>
#include <QLibrary>
#include <QLineEdit>
#include <QPlainTextEdit>
#include <QProcess>
#include <QQuickItem>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QSettings>
#include <QStandardPaths>
#include <QTextEdit>
#include <QThreadPool>

#include <cmath>

#ifdef _WIN32
# include <initguid.h>
# include <mfapi.h>
# include <mfidl.h>
# include <mfreadwrite.h>
# include <wrl/client.h>
#endif

namespace {

QString serializeEqBands(const QList<double> &bands)
{
    QStringList parts;
    parts.reserve(bands.size());
    for (double b : bands)
        parts.append(QString::number(b, 'f', 1));
    return parts.join(QChar(' '));
}

qint64 parseTimestampToMs(const QString &ts)
{
    static const QRegularExpression rx(QStringLiteral(R"((\d{1,2}):(\d{2}):(\d{2})[,.](\d{3}))"));
    const QRegularExpressionMatch m = rx.match(ts);
    if (m.hasMatch())
    {
        return m.captured(1).toLongLong() * 3600000LL
             + m.captured(2).toLongLong() * 60000LL
             + m.captured(3).toLongLong() * 1000LL
             + m.captured(4).toLongLong();
    }
    static const QRegularExpression rxShort(QStringLiteral(R"((\d{1,2}):(\d{2})[,.](\d{3}))"));
    const QRegularExpressionMatch m2 = rxShort.match(ts);
    if (m2.hasMatch())
    {
        return m2.captured(1).toLongLong() * 60000LL
             + m2.captured(2).toLongLong() * 1000LL
             + m2.captured(3).toLongLong();
    }
    return -1;
}

QString extractEpisodeToken(const QString &name)
{
    static const QRegularExpression epRx(QStringLiteral(R"([Ss](\d{1,2})[Ee](\d{1,3}))"));
    const QRegularExpressionMatch m = epRx.match(name);
    if (m.hasMatch())
        return QStringLiteral("s%1e%2").arg(m.captured(1).toInt(), 2, 10, QChar('0'))
                                     .arg(m.captured(2).toInt(), 2, 10, QChar('0'));
    return {};
}

QString normalizeMatchStem(const QString &name)
{
    QString s = QFileInfo(name).completeBaseName().toLower();
    s.remove(QRegularExpression(QStringLiteral(R"([^a-z0-9]+)")));
    return s;
}

QString categoryForActionName(const char *cfgName)
{
    if (!cfgName)
        return QStringLiteral("Basic");
    const QString s = QString::fromLatin1(cfgName);
    if (s.contains(QStringLiteral("fullscreen")) || s.contains(QStringLiteral("quit"))
        || s.contains(QStringLiteral("intf-")) || s.contains(QStringLiteral("boss")))
        return QStringLiteral("Basic");
    if (s.contains(QStringLiteral("vol")) || s.contains(QStringLiteral("audio")) || s.contains(QStringLiteral("mute")))
        return QStringLiteral("Audio");
    if (s.contains(QStringLiteral("sub")) || s.contains(QStringLiteral("spu")))
        return QStringLiteral("Subtitles");
    if (s.contains(QStringLiteral("crop")) || s.contains(QStringLiteral("aspect"))
        || s.contains(QStringLiteral("zoom")) || s.contains(QStringLiteral("snapshot"))
        || s.contains(QStringLiteral("deinterlace")) || s.contains(QStringLiteral("wallpaper")))
        return QStringLiteral("Video");
    if (s.contains(QStringLiteral("nav-")) || s.contains(QStringLiteral("chapter"))
        || s.contains(QStringLiteral("title")) || s.contains(QStringLiteral("disc")))
        return QStringLiteral("Navigation");
    return QStringLiteral("Playback");
}

/* Peak level of each of the barCount equal slices of an audio file, 0..1.
 * Empty when the file can not be decoded: the seek bar then stays plain. */
QVariantList decodePeaks(const QString &path, int barCount, const std::atomic_bool &cancelled)
{
    QVariantList bars;
#ifdef _WIN32
    using Microsoft::WRL::ComPtr;
    // resolved at runtime: Windows N editions do not ship Media Foundation
    const auto startup = reinterpret_cast<decltype(&MFStartup)>(QLibrary::resolve("mfplat", "MFStartup"));
    const auto shutdown = reinterpret_cast<decltype(&MFShutdown)>(QLibrary::resolve("mfplat", "MFShutdown"));
    const auto createType = reinterpret_cast<decltype(&MFCreateMediaType)>(QLibrary::resolve("mfplat", "MFCreateMediaType"));
    const auto createReader = reinterpret_cast<decltype(&MFCreateSourceReaderFromURL)>(
        QLibrary::resolve("mfreadwrite", "MFCreateSourceReaderFromURL"));
    if (!startup || !shutdown || !createType || !createReader || FAILED(CoInitializeEx(nullptr, COINIT_MULTITHREADED)))
        return bars;
    if (SUCCEEDED(startup(MF_VERSION, MFSTARTUP_LITE)))
    {
        ComPtr<IMFSourceReader> reader;
        ComPtr<IMFMediaType> type;
        PROPVARIANT duration{};
        const std::wstring file = QDir::toNativeSeparators(path).toStdWString();
        const DWORD audio = MF_SOURCE_READER_FIRST_AUDIO_STREAM;
        if (SUCCEEDED(createReader(file.c_str(), nullptr, &reader))
            && SUCCEEDED(createType(&type))
            && SUCCEEDED(type->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Audio))
            && SUCCEEDED(type->SetGUID(MF_MT_SUBTYPE, MFAudioFormat_PCM))
            && SUCCEEDED(type->SetUINT32(MF_MT_AUDIO_BITS_PER_SAMPLE, 16))
            && SUCCEEDED(reader->SetStreamSelection(MF_SOURCE_READER_ALL_STREAMS, FALSE))
            && SUCCEEDED(reader->SetStreamSelection(audio, TRUE))
            && SUCCEEDED(reader->SetCurrentMediaType(audio, nullptr, type.Get()))
            && SUCCEEDED(reader->GetPresentationAttribute(MF_SOURCE_READER_MEDIASOURCE, MF_PD_DURATION, &duration))
            && duration.uhVal.QuadPart > 0)
        {
            QVector<int> peaks(barCount, 0);
            int loudest = 0;
            for (;;)
            {
                DWORD flags = 0;
                LONGLONG time = 0;
                ComPtr<IMFSample> sample;
                if (cancelled || FAILED(reader->ReadSample(audio, 0, nullptr, &flags, &time, &sample))
                    || (flags & MF_SOURCE_READERF_ENDOFSTREAM))
                    break;
                ComPtr<IMFMediaBuffer> buffer;
                BYTE *data = nullptr;
                DWORD size = 0;
                if (!sample || FAILED(sample->ConvertToContiguousBuffer(&buffer))
                    || FAILED(buffer->Lock(&data, nullptr, &size)))
                    continue;
                int peak = 0;
                const auto *pcm = reinterpret_cast<const int16_t *>(data);
                for (DWORD i = 0; i < size / sizeof(*pcm); ++i)
                    peak = std::max(peak, std::abs(int(pcm[i])));
                buffer->Unlock();
                const int bar = qBound(0, int(double(time) / duration.uhVal.QuadPart * barCount), barCount - 1);
                peaks[bar] = std::max(peaks[bar], peak);
                loudest = std::max(loudest, peak);
            }
            for (int i = 0; loudest > 0 && i < barCount; ++i)
                bars.append(double(peaks[i]) / loudest);
        }
        PropVariantClear(&duration);
        shutdown();
    }
    CoUninitialize();
#else
    // shortcut: no waveform outside Windows, needs a decoder that is not Media Foundation
    Q_UNUSED(path) Q_UNUSED(barCount) Q_UNUSED(cancelled)
#endif
    return bars;
}

struct ThumbReqCtx
{
    QPointer<RedesignController> owner;
    quint64 id = 0;
    QString url;
    double pos = 0.0;
};

} // namespace

RedesignController::RedesignController(qt_intf_t *intf, QObject *parent)
    : QObject(parent)
    , m_intf(intf)
    , m_shuttingDown(std::make_shared<std::atomic_bool>(false))
{
    m_bgPool.setMaxThreadCount(2);
    QSettings *s = getSettings();
    m_subTimelineEnabled = s->value("Redesign/subTimeline", false).toBool();
    m_waveformEnabled = s->value("Redesign/waveform", true).toBool();
    m_showMetadataInPlayer = s->value("Redesign/showMetadata", true).toBool();
    m_shortcutOsdEnabled = s->value("MainWindow/shortcut-osd", true).toBool();
    m_developerMode = s->value("Redesign/developerMode", false).toBool();

    m_thumbDebounceTimer.setSingleShot(true);
    m_thumbDebounceTimer.setInterval(65);
    connect(&m_thumbDebounceTimer, &QTimer::timeout, this, &RedesignController::dispatchSeekThumbnail);

    m_sleepTimer.setInterval(60000);
    connect(&m_sleepTimer, &QTimer::timeout, this, [this]() {
        if (m_sleepMinutesRemaining <= 1)
        {
            m_sleepTimer.stop();
            m_sleepMinutesRemaining = 0;
            emit sleepTimerChanged();
            if (THEMIM && THEMIM->getPlayingState() == PlayerController::PLAYING_STATE_PLAYING && THEMPL)
                THEMPL->pause();
            return;
        }
        --m_sleepMinutesRemaining;
        emit sleepTimerChanged();
    });

    if (qApp)
        qApp->installEventFilter(this);

    // Clear per-media subtitle timing indicator and auto-attach saved batch subtitles when media switches
    if (THEMIM)
    {
        connect(THEMIM, &PlayerController::inputChanged, this, [this](bool hasInput) {
            if (m_subTimingModified)
            {
                m_subTimingModified = false;
                emit subTimingModifiedChanged();
            }
            if (!hasInput)
                return;
            input_item_t *item = THEMIM->getInput();
            if (!item)
                return;
            char *uri = input_item_GetURI(item);
            if (!uri)
                return;
            const QString mrl = QString::fromUtf8(uri);
            free(uri);
            const QString pairedSub = pairedSubtitleForMedia(mrl);
            if (!pairedSub.isEmpty())
                attachSubtitleToMedia(mrl, pairedSub);
        });
    }
}

RedesignController::~RedesignController()
{
    m_shuttingDown->store(true);
    {
        QMutexLocker locker(&m_interruptMutex);
        for (vlc_interrupt *intr : std::as_const(m_activeInterrupts))
            vlc_interrupt_kill(intr);
    }
    m_bgPool.waitForDone();

    if (m_thumbPreparser)
    {
        vlc_preparser_Cancel(m_thumbPreparser, nullptr);
        if (m_activeThumbReq)
        {
            vlc_preparser_req_Release(m_activeThumbReq);
            m_activeThumbReq = nullptr;
            m_activeThumbId = 0;
        }
        vlc_preparser_Delete(m_thumbPreparser);
        m_thumbPreparser = nullptr;
    }
}

bool RedesignController::eventFilter(QObject *watched, QEvent *event)
{
    if (!event)
        return false;
    if (event->type() == QEvent::KeyPress && m_shortcutOsdEnabled)
    {
        auto *ke = static_cast<QKeyEvent *>(event);
        if (!ke->isAutoRepeat() && ke->key() != Qt::Key_unknown)
        {
            QWidget *fw = QApplication::focusWidget();
            bool typingInText = qobject_cast<QLineEdit *>(fw) || qobject_cast<QTextEdit *>(fw)
                             || qobject_cast<QPlainTextEdit *>(fw);
            if (!typingInText)
            {
                if (auto *qw = qobject_cast<QQuickWindow *>(QGuiApplication::focusWindow()))
                {
                    if (QQuickItem *fi = qw->activeFocusItem())
                    {
                        if (fi->inherits("QQuickTextInput") || fi->inherits("QQuickTextEdit"))
                            typingInText = true;
                    }
                }
            }
            MainCtx *mi = MainCtx::getInstance();
            if (!typingInText && mi && !QApplication::activeModalWidget())
            {
                static QElapsedTimer s_dedupTimer;
                static int s_lastKey = 0;
                if (s_dedupTimer.isValid() && s_dedupTimer.elapsed() < 25 && s_lastKey == ke->key())
                    return QObject::eventFilter(watched, event);
                s_dedupTimer.restart();
                s_lastKey = ke->key();

                const int vlcKey = qtEventToVLCKey(ke);
                const QString keyLabel = VLCKeyToString(vlcKey, true);
                if (ke->key() == Qt::Key_Backslash && (ke->modifiers() & Qt::ControlModifier))
                {
                    mi->setHideUI(!mi->hideUI());
                    mi->triggerShortcutOsd(mi->hideUI() ? qtr("Hide UI") : qtr("Show UI"), QStringLiteral("Ctrl + \\"));
                    return true;
                }
                if (ke->key() == Qt::Key_B && (ke->modifiers() & Qt::ControlModifier))
                {
                    if (mi->isPlayerView())
                    {
                        mi->setRightDrawerTab(1);
                        if (SidePanelCtx *pq = mi->getPlayqueuePanel())
                            pq->setVisible(true);
                    }
                }
                if (THEMIM && THEMIM->hasInput() && mi->isPlayerView())
                {
                    const Qt::KeyboardModifiers mods = ke->modifiers() & ~Qt::KeypadModifier;
                    if (mods == Qt::NoModifier)
                    {
                        QString actionText;
                        switch (ke->key())
                        {
                        case Qt::Key_Space: actionText = THEMIM->getPlayingState() == PlayerController::PLAYING_STATE_PLAYING ? qtr("Paused") : qtr("Playing"); break;
                        case Qt::Key_C: actionText = qtr("Cycle Crop"); break;
                        case Qt::Key_A: actionText = qtr("Cycle Aspect Ratio"); break;
                        case Qt::Key_V: actionText = qtr("Cycle Subtitle Track"); break;
                        case Qt::Key_B: actionText = qtr("Cycle Audio Track"); break;
                        case Qt::Key_M: actionText = THEMIM->isMuted() ? qtr("Unmute") : qtr("Mute"); break;
                        case Qt::Key_F: actionText = qtr("Toggle Fullscreen"); break;
                        case Qt::Key_S: actionText = qtr("Stop Playback"); break;
                        case Qt::Key_N: actionText = qtr("Next Item"); break;
                        case Qt::Key_P: actionText = qtr("Previous Item"); break;
                        case Qt::Key_Left: actionText = qtr("Seek Backward"); break;
                        case Qt::Key_Right: actionText = qtr("Seek Forward"); break;
                        case Qt::Key_Up: actionText = qtr("Volume Up"); break;
                        case Qt::Key_Down: actionText = qtr("Volume Down"); break;
                        case Qt::Key_BracketLeft: actionText = qtr("Slower Playback"); break;
                        case Qt::Key_BracketRight: actionText = qtr("Faster Playback"); break;
                        case Qt::Key_Equal: actionText = qtr("Normal Speed (1.0x)"); break;
                        default: break;
                        }
                        if (!actionText.isEmpty())
                            mi->triggerShortcutOsd(actionText, QStringLiteral("Pressed ") + keyLabel);
                    }
                }
            }
        }
    }
    return QObject::eventFilter(watched, event);
}

void RedesignController::setSubTimelineEnabled(bool enabled)
{
    if (m_subTimelineEnabled == enabled)
        return;
    m_subTimelineEnabled = enabled;
    getSettings()->setValue("Redesign/subTimeline", enabled);
    emit uiPrefsChanged();
}

void RedesignController::setWaveformEnabled(bool enabled)
{
    if (m_waveformEnabled == enabled)
        return;
    m_waveformEnabled = enabled;
    getSettings()->setValue("Redesign/waveform", enabled);
    emit uiPrefsChanged();
}

void RedesignController::setShowMetadataInPlayer(bool enabled)
{
    if (m_showMetadataInPlayer == enabled)
        return;
    m_showMetadataInPlayer = enabled;
    getSettings()->setValue("Redesign/showMetadata", enabled);
    emit uiPrefsChanged();
}

void RedesignController::setShortcutOsdEnabled(bool enabled)
{
    if (m_shortcutOsdEnabled == enabled)
        return;
    m_shortcutOsdEnabled = enabled;
    getSettings()->setValue("MainWindow/shortcut-osd", enabled);
    emit uiPrefsChanged();
}

void RedesignController::setDeveloperMode(bool enabled)
{
    if (m_developerMode == enabled)
        return;
    m_developerMode = enabled;
    getSettings()->setValue("Redesign/developerMode", enabled);
    emit uiPrefsChanged();
}

bool RedesignController::getConfigBool(const QString &key, bool fallback) const
{
    const QByteArray name = key.toUtf8();
    module_config_t *cfg = config_FindConfig(name.constData());
    if (!cfg || !IsConfigIntegerType(cfg->i_type))
        return fallback;
    return config_GetInt(name.constData()) != 0;
}

void RedesignController::setConfigBool(const QString &key, bool val, const QString &liveVar)
{
    const QByteArray name = key.toUtf8();
    module_config_t *cfg = config_FindConfig(name.constData());
    if (!cfg || !IsConfigIntegerType(cfg->i_type))
        return;
    config_PutInt(name.constData(), val ? 1 : 0);
    if (!liveVar.isEmpty() && THEMIM)
    {
        const QByteArray lv = liveVar.toUtf8();
        for (const auto &vout : THEMIM->getVouts())
            var_SetBool(vout.get(), lv.constData(), val);
        if (const auto aout = THEMIM->getAout())
            var_SetBool(aout.get(), lv.constData(), val);
    }
}

int RedesignController::getConfigInt(const QString &key, int fallback) const
{
    const QByteArray name = key.toUtf8();
    module_config_t *cfg = config_FindConfig(name.constData());
    if (!cfg || !IsConfigIntegerType(cfg->i_type))
        return fallback;
    return static_cast<int>(config_GetInt(name.constData()));
}

void RedesignController::setConfigInt(const QString &key, int val, const QString &liveVar)
{
    const QByteArray name = key.toUtf8();
    module_config_t *cfg = config_FindConfig(name.constData());
    if (!cfg || !IsConfigIntegerType(cfg->i_type))
        return;
    config_PutInt(name.constData(), val);
    if (!liveVar.isEmpty() && THEMIM)
    {
        const QByteArray lv = liveVar.toUtf8();
        for (const auto &vout : THEMIM->getVouts())
            var_SetInteger(vout.get(), lv.constData(), val);
        if (const auto aout = THEMIM->getAout())
            var_SetInteger(aout.get(), lv.constData(), val);
    }
}

double RedesignController::getConfigFloat(const QString &key, double fallback) const
{
    const QByteArray name = key.toUtf8();
    module_config_t *cfg = config_FindConfig(name.constData());
    if (!cfg || !IsConfigFloatType(cfg->i_type))
        return fallback;
    return static_cast<double>(config_GetFloat(name.constData()));
}

void RedesignController::setConfigFloat(const QString &key, double val, const QString &liveVar)
{
    const QByteArray name = key.toUtf8();
    module_config_t *cfg = config_FindConfig(name.constData());
    if (!cfg || !IsConfigFloatType(cfg->i_type))
        return;
    config_PutFloat(name.constData(), static_cast<float>(val));
    if (!liveVar.isEmpty() && THEMIM)
    {
        const QByteArray lv = liveVar.toUtf8();
        for (const auto &vout : THEMIM->getVouts())
            var_SetFloat(vout.get(), lv.constData(), static_cast<float>(val));
        if (const auto aout = THEMIM->getAout())
            var_SetFloat(aout.get(), lv.constData(), static_cast<float>(val));
    }
}

QString RedesignController::getConfigString(const QString &key, const QString &fallback) const
{
    const QByteArray name = key.toUtf8();
    module_config_t *cfg = config_FindConfig(name.constData());
    if (!cfg || !IsConfigStringType(cfg->i_type))
        return fallback;
    char *psz = config_GetPsz(name.constData());
    const QString out = psz ? QString::fromUtf8(psz) : fallback;
    free(psz);
    return out;
}

void RedesignController::setConfigString(const QString &key, const QString &val, const QString &liveVar)
{
    const QByteArray name = key.toUtf8();
    module_config_t *cfg = config_FindConfig(name.constData());
    if (!cfg || !IsConfigStringType(cfg->i_type))
        return;
    const QByteArray valueUtf8 = val.toUtf8();
    config_PutPsz(name.constData(), valueUtf8.constData());
    if (!liveVar.isEmpty() && THEMIM)
    {
        const QByteArray lv = liveVar.toUtf8();
        for (const auto &vout : THEMIM->getVouts())
            var_SetString(vout.get(), lv.constData(), valueUtf8.constData());
        if (const auto aout = THEMIM->getAout())
            var_SetString(aout.get(), lv.constData(), valueUtf8.constData());
    }
}

QVariantList RedesignController::getConfigChoices(const QString &key) const
{
    QVariantList result;
    const QByteArray name = key.toUtf8();
    module_config_t *cfg = config_FindConfig(name.constData());
    if (!cfg)
        return result;

    if (IsConfigStringType(cfg->i_type))
    {
        char **values = nullptr;
        char **texts = nullptr;
        const ssize_t count = config_GetPszChoices(name.constData(), &values, &texts);
        for (ssize_t i = 0; i < count; ++i)
        {
            result.append(QVariantMap{
                {QStringLiteral("text"), texts[i] ? QString::fromUtf8(texts[i]) : QString::fromUtf8(values[i])},
                {QStringLiteral("value"), values[i] ? QString::fromUtf8(values[i]) : QString()}
            });
            free(texts[i]);
            free(values[i]);
        }
        free(texts);
        free(values);
    }
    else if (IsConfigIntegerType(cfg->i_type))
    {
        int64_t *values = nullptr;
        char **texts = nullptr;
        const ssize_t count = config_GetIntChoices(name.constData(), &values, &texts);
        for (ssize_t i = 0; i < count; ++i)
        {
            result.append(QVariantMap{
                {QStringLiteral("text"), texts[i] ? QString::fromUtf8(texts[i]) : QString::number(values[i])},
                {QStringLiteral("value"), static_cast<int>(values[i])}
            });
            free(texts[i]);
        }
        free(texts);
        free(values);
    }
    return result;
}

QVariantList RedesignController::getModuleChoices(const QString &capability) const
{
    QVariantList result;
    result.append(QVariantMap{{QStringLiteral("text"), qtr("Automatic")}, {QStringLiteral("value"), QString()}});
    const QByteArray capUtf8 = capability.toUtf8();
    size_t count = 0;
    module_t **list = module_list_get(&count);
    for (size_t i = 0; i < count; ++i)
    {
        if (module_provides(list[i], capUtf8.constData()))
        {
            const char *obj = module_get_object(list[i]);
            const char *longName = module_GetLongName(list[i]);
            result.append(QVariantMap{
                {QStringLiteral("text"), longName ? QString::fromUtf8(longName) : QString::fromUtf8(obj)},
                {QStringLiteral("value"), QString::fromUtf8(obj)}
            });
        }
    }
    module_list_free(list);
    return result;
}

QString RedesignController::getConfigText(const QString &key) const
{
    const module_config_t *cfg = config_FindConfig(key.toUtf8().constData());
    if (cfg && IsConfigFloatType(cfg->i_type))
        return QString::number(getConfigFloat(key));
    if (cfg && IsConfigIntegerType(cfg->i_type))
        return QString::number(getConfigInt(key));
    return getConfigString(key);
}

void RedesignController::setConfigText(const QString &key, const QString &val)
{
    const module_config_t *cfg = config_FindConfig(key.toUtf8().constData());
    if (!cfg || IsConfigStringType(cfg->i_type))
        return setConfigString(key, val);

    bool ok = false;
    const double number = val.toDouble(&ok);
    if (!ok)
        return; // keep the previous value
    if (IsConfigFloatType(cfg->i_type))
        setConfigFloat(key, qBound(double(cfg->min.f), number, double(cfg->max.f)));
    else
        setConfigInt(key, int(qBound(double(cfg->min.i), std::round(number), double(cfg->max.i))));
}

QString RedesignController::getConfigHelp(const QString &key) const
{
    const module_config_t *cfg = config_FindConfig(key.toUtf8().constData());
    if (!cfg)
    {
        qWarning() << "unknown VLC option" << key;
        return {};
    }
    return cfg->psz_longtext ? qfut(cfg->psz_longtext) : QString();
}

void RedesignController::setSubtitleScale(int percent)
{
    percent = qBound(10, percent, 500);
    config_PutInt("sub-text-scale", percent);
    vlc_player_locker lock{ m_intf->p_player };
    vlc_player_SetSubtitleTextScale(m_intf->p_player, percent);
}

void RedesignController::saveConfig()
{
    config_SaveConfigFile(m_intf);
    if (MainCtx::getInstance())
        MainCtx::getInstance()->reloadPrefs();
}

void RedesignController::resetPreferences()
{
    config_ResetAll();
    config_SaveConfigFile(m_intf);
    if (MainCtx::getInstance())
        MainCtx::getInstance()->reloadPrefs();
}

QVariant RedesignController::getUiSetting(const QString &key, const QVariant &fallback) const
{
    return getSettings()->value(QStringLiteral("Redesign/") + key, fallback);
}

void RedesignController::setUiSetting(const QString &key, const QVariant &val)
{
    getSettings()->setValue(QStringLiteral("Redesign/") + key, val);
    emit uiPrefsChanged();
}

QString RedesignController::changeColonFilterString(const char *filterVar, const char *filterName, bool add) const
{
    char *raw = nullptr;
    if (strcmp(filterVar, "audio-filter") == 0)
    {
        if (const auto aout = THEMIM ? THEMIM->getAout() : SharedAOut{}; aout)
            raw = var_GetString(aout.get(), filterVar);
    }
    else if (const auto vout = THEMIM ? THEMIM->getVout() : SharedVOutThread{}; vout)
    {
        raw = var_GetString(vout.get(), filterVar);
    }
    if (!raw)
        raw = config_GetPsz(filterVar);

    QStringList list = raw ? QString::fromUtf8(raw).split(QChar(':'), Qt::SkipEmptyParts) : QStringList();
    free(raw);

    const QString needle = QString::fromUtf8(filterName);
    if (add && !list.contains(needle))
        list.append(needle);
    else if (!add)
        list.removeAll(needle);

    return list.join(QChar(':'));
}

void RedesignController::applyColonFilterLive(const char *filterVar, const QString &value) const
{
    const QByteArray valUtf8 = value.toUtf8();
    config_PutPsz(filterVar, valUtf8.constData());
    if (!THEMIM)
        return;
    for (const auto &vout : THEMIM->getVouts())
        var_SetString(vout.get(), filterVar, valUtf8.constData());
}

bool RedesignController::isVideoFilterEnabled(const QString &filterName) const
{
    char *raw = nullptr;
    if (const auto vout = THEMIM ? THEMIM->getVout() : SharedVOutThread{}; vout)
        raw = var_GetString(vout.get(), "video-filter");
    if (!raw)
        raw = config_GetPsz("video-filter");
    const QStringList list = raw ? QString::fromUtf8(raw).split(QChar(':'), Qt::SkipEmptyParts) : QStringList();
    free(raw);
    return list.contains(filterName);
}

void RedesignController::setVideoFilterEnabled(const QString &filterName, bool enabled)
{
    const QByteArray fname = filterName.toUtf8();
    if (!module_exists(fname.constData()))
        return;
    const QString updated = changeColonFilterString("video-filter", fname.constData(), enabled);
    applyColonFilterLive("video-filter", updated);
    emit filterStateChanged();
}

int RedesignController::videoFlipMode() const
{
    if (!isVideoFilterEnabled(QStringLiteral("transform")))
        return 0;
    const QString mode = getConfigString(QStringLiteral("transform-type"), QStringLiteral("90"));
    if (mode == QLatin1String("hflip"))
        return 1;
    if (mode == QLatin1String("vflip"))
        return 2;
    return 0;
}

void RedesignController::setVideoFlipMode(int mode)
{
    if (mode == 0)
    {
        const QString cur = getConfigString(QStringLiteral("transform-type"));
        if (cur == QLatin1String("hflip") || cur == QLatin1String("vflip"))
            setVideoFilterEnabled(QStringLiteral("transform"), false);
        emit filterStateChanged();
        return;
    }
    const QString tType = (mode == 1) ? QStringLiteral("hflip") : QStringLiteral("vflip");
    setConfigString(QStringLiteral("transform-type"), tType, QStringLiteral("transform-type"));
    setVideoFilterEnabled(QStringLiteral("transform"), true);
}

int RedesignController::videoRotateDegrees() const
{
    if (!isVideoFilterEnabled(QStringLiteral("transform")))
        return 0;
    const QString mode = getConfigString(QStringLiteral("transform-type"));
    if (mode == QLatin1String("90")) return 90;
    if (mode == QLatin1String("180")) return 180;
    if (mode == QLatin1String("270")) return 270;
    return 0;
}

void RedesignController::setVideoRotateDegrees(int degrees)
{
    if (degrees == 0)
    {
        setVideoFilterEnabled(QStringLiteral("transform"), false);
        return;
    }
    setConfigString(QStringLiteral("transform-type"), QString::number(degrees), QStringLiteral("transform-type"));
    setVideoFilterEnabled(QStringLiteral("transform"), true);
}

bool RedesignController::isAudioFilterEnabled(const QString &filterName) const
{
    char *raw = nullptr;
    if (const auto aout = THEMIM ? THEMIM->getAout() : SharedAOut{}; aout)
        raw = var_GetString(aout.get(), "audio-filter");
    if (!raw)
        raw = config_GetPsz("audio-filter");
    const QStringList list = raw ? QString::fromUtf8(raw).split(QChar(':'), Qt::SkipEmptyParts) : QStringList();
    free(raw);
    return list.contains(filterName);
}

void RedesignController::setAudioFilterEnabled(const QString &filterName, bool enabled)
{
    const QByteArray fname = filterName.toUtf8();
    if (!module_exists(fname.constData()))
        return;
    const QString updated = changeColonFilterString("audio-filter", fname.constData(), enabled);
    config_PutPsz("audio-filter", updated.toUtf8().constData());
    if (m_intf && m_intf->p_player)
        vlc_player_aout_EnableFilter(m_intf->p_player, fname.constData(), enabled);
    emit filterStateChanged();
}

QVariantList RedesignController::eqPresets() const
{
    QVariantList list;
    for (int i = 0; i < NB_PRESETS; ++i)
    {
        QVariantList bands;
        for (int b = 0; b < EQZ_BANDS_MAX; ++b)
            bands.append(static_cast<double>(eqz_preset_10b[i].f_amp[b]));
        list.append(QVariantMap{
            {QStringLiteral("id"), QString::fromLatin1(preset_list[i])},
            {QStringLiteral("name"), qfut(preset_list_text[i])},
            {QStringLiteral("preamp"), static_cast<double>(eqz_preset_10b[i].f_preamp)},
            {QStringLiteral("bands"), bands}
        });
    }
    return list;
}

int RedesignController::currentEqPresetIndex() const
{
    const QString cur = getConfigString(QStringLiteral("equalizer-preset"), QStringLiteral("flat"));
    for (int i = 0; i < NB_PRESETS; ++i)
    {
        if (cur == QLatin1String(preset_list[i]))
            return i;
    }
    return 0;
}

void RedesignController::applyEqPreset(int presetIndex)
{
    if (presetIndex < 0 || presetIndex >= NB_PRESETS)
        return;
    const QString presetId = QString::fromLatin1(preset_list[presetIndex]);
    config_PutPsz("equalizer-preset", presetId.toUtf8().constData());
    config_PutFloat("equalizer-preamp", eqz_preset_10b[presetIndex].f_preamp);

    QList<double> bands;
    for (int b = 0; b < EQZ_BANDS_MAX; ++b)
        bands.append(static_cast<double>(eqz_preset_10b[presetIndex].f_amp[b]));
    const QString bandStr = serializeEqBands(bands);
    config_PutPsz("equalizer-bands", bandStr.toUtf8().constData());

    if (const auto aout = THEMIM ? THEMIM->getAout() : SharedAOut{}; aout)
    {
        var_SetString(aout.get(), "equalizer-preset", presetId.toUtf8().constData());
        var_SetFloat(aout.get(), "equalizer-preamp", eqz_preset_10b[presetIndex].f_preamp);
        var_SetString(aout.get(), "equalizer-bands", bandStr.toUtf8().constData());
    }
    emit filterStateChanged();
}

QVariantList RedesignController::eqBands() const
{
    QString raw = getConfigString(QStringLiteral("equalizer-bands"));
    if (const auto aout = THEMIM ? THEMIM->getAout() : SharedAOut{}; aout)
    {
        if (var_Type(aout.get(), "equalizer-bands") == VLC_VAR_STRING)
        {
            char *p = var_GetString(aout.get(), "equalizer-bands");
            if (p)
            {
                raw = QString::fromUtf8(p);
                free(p);
            }
        }
    }
    const QStringList parts = raw.split(QChar(' '), Qt::SkipEmptyParts);
    QVariantList out;
    for (int i = 0; i < EQZ_BANDS_MAX; ++i)
    {
        double val = (i < parts.size()) ? parts.at(i).toDouble() : 0.0;
        out.append(val);
    }
    return out;
}

void RedesignController::setEqBand(int bandIndex, double dbValue)
{
    if (bandIndex < 0 || bandIndex >= EQZ_BANDS_MAX)
        return;
    const QVariantList cur = eqBands();
    QList<double> next;
    for (int i = 0; i < EQZ_BANDS_MAX; ++i)
        next.append(i == bandIndex ? dbValue : cur.at(i).toDouble());
    const QString s = serializeEqBands(next);
    setConfigString(QStringLiteral("equalizer-bands"), s, QStringLiteral("equalizer-bands"));
    emit filterStateChanged();
}

double RedesignController::eqPreamp() const
{
    if (const auto aout = THEMIM ? THEMIM->getAout() : SharedAOut{}; aout)
        return static_cast<double>(var_InheritFloat(aout.get(), "equalizer-preamp"));
    return getConfigFloat(QStringLiteral("equalizer-preamp"), 12.0);
}

void RedesignController::setEqPreamp(double dbValue)
{
    setConfigFloat(QStringLiteral("equalizer-preamp"), dbValue, QStringLiteral("equalizer-preamp"));
    emit filterStateChanged();
}

bool RedesignController::eqTwoPass() const
{
    if (const auto aout = THEMIM ? THEMIM->getAout() : SharedAOut{}; aout)
        return var_InheritBool(aout.get(), "equalizer-2pass");
    return getConfigBool(QStringLiteral("equalizer-2pass"), false);
}

void RedesignController::setEqTwoPass(bool enabled)
{
    setConfigBool(QStringLiteral("equalizer-2pass"), enabled, QStringLiteral("equalizer-2pass"));
    emit filterStateChanged();
}

void RedesignController::testAudioOutput()
{
    // Subtle quick feedback toggle or trigger playback verification
    if (!THEMIM)
        return;
    if (THEMIM->getPlayingState() != PlayerController::PLAYING_STATE_PLAYING && THEMPL && !THEMPL->isEmpty())
        THEMPL->play();
}

void RedesignController::setSleepTimerMinutes(int minutes)
{
    if (minutes <= 0)
    {
        m_sleepTimer.stop();
        m_sleepMinutesRemaining = 0;
    }
    else
    {
        m_sleepMinutesRemaining = minutes;
        m_sleepTimer.start();
    }
    emit sleepTimerChanged();
}

void RedesignController::ensurePreparser()
{
    if (m_thumbPreparser || !m_intf)
        return;
    vlc_preparser_cfg cfg{};
    cfg.types = VLC_PREPARSER_TYPE_THUMBNAIL_TO_FILES;
    cfg.max_thumbnailer_threads = 1;
    cfg.timeout = VLC_TICK_FROM_SEC(4);
    cfg.external_process = false;
    m_thumbPreparser = vlc_preparser_New(VLC_OBJECT(vlc_object_instance(m_intf)), &cfg);
}

void RedesignController::requestSeekThumbnail(double posRatio)
{
    if (!THEMIM || !THEMIM->hasInput())
        return;
    input_item_t *item = THEMIM->getInput();
    if (!item)
        return;
    char *uri = input_item_GetURI(item);
    if (!uri)
        return;
    const QString mrl = QString::fromUtf8(uri);
    free(uri);

    if (mrl.isEmpty())
        return;

    m_pendingThumbPos = qBound(0.0, posRatio, 0.999);
    m_pendingThumbMrl = mrl;
    if (!m_thumbDebounceTimer.isActive())
        m_thumbDebounceTimer.start();
}

void RedesignController::dispatchSeekThumbnail()
{
    if (m_pendingThumbPos < 0.0 || !THEMIM || !THEMIM->hasInput())
        return;
    input_item_t *item = THEMIM->getInput();
    if (!item)
        return;

    ensurePreparser();
    if (!m_thumbPreparser)
        return;

    if (m_activeThumbReq)
    {
        vlc_preparser_req *oldReq = m_activeThumbReq;
        m_activeThumbReq = nullptr;
        m_activeThumbId = 0;
        vlc_preparser_Cancel(m_thumbPreparser, oldReq);
        vlc_preparser_req_Release(oldReq);
    }

    const QString tempDir = QStandardPaths::writableLocation(QStandardPaths::TempLocation);
    const int seq = ++m_seekThumbSeq;
    const QString outPath = tempDir + QStringLiteral("/vlc_seek_thumb_%1.png").arg(seq % 4);
    const QByteArray outPathUtf8 = QDir::toNativeSeparators(outPath).toUtf8();

    vlc_thumbnailer_arg arg{};
    arg.seek.type = vlc_thumbnailer_arg::seek::VLC_THUMBNAILER_SEEK_POS;
    arg.seek.pos = m_pendingThumbPos;
    arg.seek.speed = vlc_thumbnailer_arg::seek::VLC_THUMBNAILER_SEEK_FAST;
    arg.hw_dec = false;

    vlc_thumbnailer_output output{};
    output.format = VLC_THUMBNAILER_FORMAT_PNG;
    output.width = 224;
    output.height = 126;
    output.crop = false;
    output.file_path = outPathUtf8.constData();
    output.creat_mode = 0600;

    static const vlc_thumbnailer_to_files_cbs cbs = {
        &RedesignController::onThumbnailCompleted
    };

    const quint64 reqId = ++m_nextThumbId;
    const QString thumbUrl = QUrl::fromLocalFile(outPath).toString() + QStringLiteral("?v=%1").arg(seq);
    const double thumbPos = m_pendingThumbPos;
    auto *ctx = new ThumbReqCtx{ QPointer<RedesignController>(this), reqId, thumbUrl, thumbPos };

    vlc_preparser_req *req = vlc_preparser_req_NewThumbnailToFiles(
        m_thumbPreparser, item, &arg, &output, 1, &cbs, ctx);
    if (!req)
    {
        delete ctx;
        return;
    }

    m_activeThumbReq = req;
    m_activeThumbId = reqId;
    if (vlc_preparser_Submit(m_thumbPreparser, req) != VLC_SUCCESS)
    {
        if (m_activeThumbReq == req && m_activeThumbId == reqId)
        {
            m_activeThumbReq = nullptr;
            m_activeThumbId = 0;
        }
        vlc_preparser_req_Release(req);
        delete ctx;
    }
}

void RedesignController::onThumbnailCompleted(vlc_preparser_req *req, int status,
                                              const bool *resultArray, size_t resultCount, void *data)
{
    std::unique_ptr<ThumbReqCtx> ctx(static_cast<ThumbReqCtx *>(data));
    if (!ctx)
        return;
    const bool ok = (status == VLC_SUCCESS && resultArray && resultCount > 0 && resultArray[0]);
    const QPointer<RedesignController> owner = ctx->owner;
    const quint64 reqId = ctx->id;
    const QString url = ctx->url;
    const double pos = ctx->pos;
    if (!owner)
        return;
    QMetaObject::invokeMethod(owner.data(), [owner, req, reqId, ok, url, pos]() {
        if (!owner)
            return;
        if (owner->m_activeThumbReq == req && owner->m_activeThumbId == reqId)
        {
            vlc_preparser_req_Release(owner->m_activeThumbReq);
            owner->m_activeThumbReq = nullptr;
            owner->m_activeThumbId = 0;
        }
        if (ok && !owner->m_shuttingDown->load())
        {
            owner->m_seekThumbUrl = url;
            owner->m_seekThumbPos = pos;
            emit owner->seekThumbnailReady(url, pos);
        }
    }, Qt::QueuedConnection);
}

QVariantList RedesignController::getSubtitleCuesForMedia(const QString &mediaMrl, double durationMs)
{
    QVariantList cues;
    if (mediaMrl.isEmpty() || durationMs <= 0.0)
        return cues;

    QString subPath = pairedSubtitleForMedia(mediaMrl);
    if (subPath.isEmpty())
    {
        for (const QVariant &row : listFolderVideosAndSubtitles(mediaMrl))
        {
            const QVariantMap m = row.toMap();
            if (m.value(QStringLiteral("videoMrl")).toString() == mediaMrl)
                subPath = m.value(QStringLiteral("subPath")).toString();
        }
    }
    else
    {
        const QUrl su(subPath);
        if (su.isLocalFile())
            subPath = su.toLocalFile();
    }

    if (subPath.isEmpty())
        return cues;

    QFile f(subPath);
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text))
        return cues;

    const QString content = QString::fromUtf8(f.readAll());
    static const QRegularExpression spanRx(
        QStringLiteral(R"(([\d:,\.]+)\s*-->\s*([\d:,\.]+))"));
    QRegularExpressionMatchIterator it = spanRx.globalMatch(content);
    while (it.hasNext() && cues.size() < 600)
    {
        const QRegularExpressionMatch m = it.next();
        const qint64 st = parseTimestampToMs(m.captured(1));
        const qint64 en = parseTimestampToMs(m.captured(2));
        if (st >= 0 && en > st)
        {
            const double startRatio = qBound(0.0, static_cast<double>(st) / durationMs, 1.0);
            const double endRatio = qBound(startRatio, static_cast<double>(en) / durationMs, 1.0);
            cues.append(QVariantMap{
                {QStringLiteral("start"), startRatio},
                {QStringLiteral("end"), endRatio}
            });
        }
    }
    return cues;
}

QVariantList RedesignController::getWaveformBars(const QString &mediaMrl, int barCount)
{
    barCount = qBound(24, barCount, 240);
    if (mediaMrl.isEmpty())
        return {};

    const QString cacheKey = mediaMrl + QLatin1Char('|') + QString::number(barCount);
    auto it = m_waveformCache.constFind(cacheKey);
    if (it != m_waveformCache.constEnd())
        return it.value();

    const QUrl url(mediaMrl);
    if (!url.isLocalFile())
        return {};

    if (m_waveformInFlight.contains(cacheKey))
        return {};

    m_waveformInFlight.insert(cacheKey);
    const QString localPath = url.toLocalFile();
    const QPointer<RedesignController> owner(this);
    const std::shared_ptr<std::atomic_bool> shuttingDown = m_shuttingDown;

    m_bgPool.start([owner, shuttingDown, mediaMrl, localPath, cacheKey, barCount]() {
        const QVariantList bars = decodePeaks(localPath, barCount, *shuttingDown);
        if (!owner || shuttingDown->load())
            return;
        QMetaObject::invokeMethod(owner.data(), [owner, mediaMrl, cacheKey, bars]() {
            if (!owner || owner->m_shuttingDown->load())
                return;
            owner->m_waveformInFlight.remove(cacheKey);
            if (owner->m_waveformCache.size() > 64)
                owner->m_waveformCache.clear();
            owner->m_waveformCache.insert(cacheKey, bars);
            emit owner->waveformReady(mediaMrl, bars);
        }, Qt::QueuedConnection);
    });
    return {};
}

void RedesignController::markSubtitleTimingModified(bool modified)
{
    if (m_subTimingModified == modified)
        return;
    m_subTimingModified = modified;
    emit subTimingModifiedChanged();
}

QString RedesignController::browseDirectory(const QString &title, const QString &initialPath) const
{
    const QString startDir = initialPath.isEmpty() ? defaultVideosFolder() : initialPath;
    const QString chosen = QFileDialog::getExistingDirectory(nullptr, title, startDir);
    return chosen;
}

QStringList RedesignController::browseFiles(const QString &title, const QString &filter, const QString &initialPath) const
{
    const QString startDir = initialPath.isEmpty() ? defaultVideosFolder() : initialPath;
    return QFileDialog::getOpenFileNames(nullptr, title, startDir, filter);
}

QString RedesignController::parentFolderPath(const QString &mrl) const
{
    if (mrl.isEmpty())
        return {};
    const QUrl url(mrl);
    if (url.isLocalFile())
        return QFileInfo(url.toLocalFile()).absolutePath();
    if (QFileInfo::exists(mrl))
    {
        const QFileInfo fi(mrl);
        return fi.isDir() ? fi.absoluteFilePath() : fi.absolutePath();
    }
    return {};
}

QString RedesignController::folderDisplayName(const QString &mrl) const
{
    const QString folder = parentFolderPath(mrl);
    if (folder.isEmpty())
        return {};
    return QDir(folder).dirName().isEmpty() ? folder : QDir(folder).dirName();
}

QVariantList RedesignController::folderBreadcrumbs(const QString &mrl) const
{
    QVariantList list;
    QString folder = parentFolderPath(mrl);
    if (folder.isEmpty() && QFileInfo::exists(mrl))
        folder = QFileInfo(mrl).absoluteFilePath();
    if (folder.isEmpty())
        return list;

    QDir dir(folder);
    QStringList parts;
    QStringList paths;
    for (int depth = 0; depth < 6; ++depth)
    {
        const QString name = dir.dirName().isEmpty() ? dir.absolutePath() : dir.dirName();
        parts.prepend(name);
        paths.prepend(dir.absolutePath());
        if (!dir.cdUp())
            break;
    }
    for (int i = 0; i < parts.size(); ++i)
    {
        list.append(QVariantMap{
            {QStringLiteral("name"), parts.at(i)},
            {QStringLiteral("path"), paths.at(i)}
        });
    }
    return list;
}

QVariantList RedesignController::listFolderVideosAndSubtitles(const QString &folderPath) const
{
    QVariantList rows;
    QString dirPath = parentFolderPath(folderPath);
    if (QFileInfo(folderPath).isDir())
        dirPath = QFileInfo(folderPath).absoluteFilePath();
    if (dirPath.isEmpty())
        return rows;

    const QDir dir(dirPath);
    const QStringList videoFilters = {
        QStringLiteral("*.mp4"), QStringLiteral("*.mkv"), QStringLiteral("*.avi"),
        QStringLiteral("*.mov"), QStringLiteral("*.webm"), QStringLiteral("*.m4v")
    };
    const QStringList subFilters = {
        QStringLiteral("*.srt"), QStringLiteral("*.ass"), QStringLiteral("*.ssa"),
        QStringLiteral("*.vtt"), QStringLiteral("*.sub")
    };

    const QFileInfoList videos = dir.entryInfoList(videoFilters, QDir::Files, QDir::Name);
    const QFileInfoList subs = dir.entryInfoList(subFilters, QDir::Files, QDir::Name);

    for (const QFileInfo &vf : videos)
    {
        const QString vEp = extractEpisodeToken(vf.fileName());
        const QString vStem = normalizeMatchStem(vf.fileName());
        QFileInfo bestSub;
        for (const QFileInfo &sf : subs)
        {
            if (normalizeMatchStem(sf.fileName()) == vStem)
            {
                bestSub = sf;
                break;
            }
            if (!vEp.isEmpty() && extractEpisodeToken(sf.fileName()) == vEp)
                bestSub = sf;
        }
        const QString pairedSaved = pairedSubtitleForMedia(QUrl::fromLocalFile(vf.absoluteFilePath()).toString());
        const QString finalSub = !pairedSaved.isEmpty()
                               ? pairedSaved
                               : (bestSub.exists() ? bestSub.absoluteFilePath() : QString());
        rows.append(QVariantMap{
            {QStringLiteral("videoName"), vf.fileName()},
            {QStringLiteral("videoPath"), vf.absoluteFilePath()},
            {QStringLiteral("videoMrl"), QUrl::fromLocalFile(vf.absoluteFilePath()).toString()},
            {QStringLiteral("subName"), finalSub.isEmpty() ? QString() : QFileInfo(finalSub).fileName()},
            {QStringLiteral("subPath"), finalSub},
            {QStringLiteral("matched"), !finalSub.isEmpty()}
        });
    }
    return rows;
}

QVariantList RedesignController::listLocalFolderItems(const QString &folderPath, bool videosOnly, bool audioOnly) const
{
    QVariantList items;
    QString dirPath = folderPath;
    const QUrl u(folderPath);
    if (u.isLocalFile())
        dirPath = u.toLocalFile();
    if (dirPath.isEmpty())
        dirPath = defaultVideosFolder();

    QDir dir(dirPath);
    if (!dir.exists())
        return items;

    QStringList filters;
    if (videosOnly)
        filters << QStringLiteral("*.mp4") << QStringLiteral("*.mkv") << QStringLiteral("*.avi")
                << QStringLiteral("*.mov") << QStringLiteral("*.webm") << QStringLiteral("*.m4v");
    else if (audioOnly)
        filters << QStringLiteral("*.mp3") << QStringLiteral("*.flac") << QStringLiteral("*.wav")
                << QStringLiteral("*.aac") << QStringLiteral("*.ogg") << QStringLiteral("*.m4a")
                << QStringLiteral("*.opus");
    else
        filters << QStringLiteral("*.mp4") << QStringLiteral("*.mkv") << QStringLiteral("*.avi")
                << QStringLiteral("*.mov") << QStringLiteral("*.webm") << QStringLiteral("*.m4v")
                << QStringLiteral("*.mp3") << QStringLiteral("*.flac") << QStringLiteral("*.wav")
                << QStringLiteral("*.aac") << QStringLiteral("*.ogg") << QStringLiteral("*.m4a");

    const QFileInfoList subDirs = dir.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
    for (const QFileInfo &d : subDirs)
    {
        items.append(QVariantMap{
            {QStringLiteral("title"), d.fileName()},
            {QStringLiteral("path"), d.absoluteFilePath()},
            {QStringLiteral("mrl"), QUrl::fromLocalFile(d.absoluteFilePath()).toString()},
            {QStringLiteral("isFolder"), true},
            {QStringLiteral("modified"), d.lastModified().toMSecsSinceEpoch()},
            {QStringLiteral("watched"), false}
        });
    }

    const QFileInfoList files = dir.entryInfoList(filters, QDir::Files, QDir::Name);
    for (const QFileInfo &f : files)
    {
        const QString mrl = QUrl::fromLocalFile(f.absoluteFilePath()).toString();
        items.append(QVariantMap{
            {QStringLiteral("title"), f.fileName()},
            {QStringLiteral("path"), f.absoluteFilePath()},
            {QStringLiteral("mrl"), mrl},
            {QStringLiteral("isFolder"), false},
            {QStringLiteral("modified"), f.lastModified().toMSecsSinceEpoch()},
            {QStringLiteral("watched"), isUrlWatched(mrl)}
        });
    }
    return items;
}

void RedesignController::requestFolderDetails(const QString &folder, const QStringList &mrls)
{
    vlc_medialibrary_t *ml = vlc_ml_instance_get(m_intf);
    if (!ml || mrls.isEmpty())
        return;
    const QPointer<RedesignController> owner(this);
    const std::shared_ptr<std::atomic_bool> shuttingDown = m_shuttingDown;
    m_bgPool.start([owner, shuttingDown, ml, folder, mrls]() {
        QVariantMap details;
        for (const QString &mrl : mrls)
        {
            if (shuttingDown->load())
                return;
            // the library stores the encoded form
            const QByteArray encoded = QUrl(mrl).toEncoded();
            vlc_ml_media_t *media = vlc_ml_get_media_by_mrl(ml, encoded.constData());
            if (!media)
                continue;
            const vlc_ml_thumbnail_t &thumb = media->thumbnails[VLC_ML_THUMBNAIL_SMALL];
            QVariantMap item{ {QStringLiteral("progress"), qBound(0.0, media->f_progress, 1.0)} };
            if (thumb.i_status == VLC_ML_THUMBNAIL_STATUS_AVAILABLE && thumb.psz_mrl)
                item.insert(QStringLiteral("thumbnail"), QString::fromUtf8(thumb.psz_mrl));
            details.insert(mrl, item);
            vlc_ml_release(media);
        }
        if (details.isEmpty() || shuttingDown->load())
            return;
        QMetaObject::invokeMethod(owner.data(), [owner, folder, details]() {
            if (owner)
                emit owner->folderDetailsReady(folder, details);
        }, Qt::QueuedConnection);
    });
}

QString RedesignController::downloadToTempFile(vlc_object_t *obj, const QString &url, bool gunzip,
                                                vlc_interrupt *interrupt,
                                                const std::shared_ptr<std::atomic_bool> &shuttingDown)
{
    if (!obj || url.isEmpty() || (shuttingDown && shuttingDown->load()))
        return {};

    vlc_interrupt *prev = interrupt ? vlc_interrupt_set(interrupt) : nullptr;
    const QByteArray urlUtf8 = url.toUtf8();
    stream_t *s = vlc_stream_NewURL(obj, urlUtf8.constData());
    if (!s)
    {
        if (interrupt)
            vlc_interrupt_set(prev);
        return {};
    }

    stream_t *src = s;
    stream_t *inflated = gunzip ? vlc_stream_FilterNew(s, "inflate") : nullptr;
    if (inflated)
        src = inflated;

    QByteArray payload;
    char buf[8192];
    for (;;)
    {
        if (shuttingDown && shuttingDown->load())
            break;
        const ssize_t n = vlc_stream_Read(src, buf, sizeof(buf));
        if (n <= 0)
            break;
        payload.append(buf, static_cast<int>(n));
        if (payload.size() > 8 * 1024 * 1024)
            break;
    }
    vlc_stream_Delete(src);
    if (interrupt)
        vlc_interrupt_set(prev);

    if (payload.isEmpty() || (shuttingDown && shuttingDown->load()))
        return {};

    const QString outPath = QStandardPaths::writableLocation(QStandardPaths::TempLocation)
                          + QStringLiteral("/vlc_sub_%1.srt").arg(qHash(url));
    QFile out(outPath);
    if (!out.open(QIODevice::WriteOnly))
        return {};
    out.write(payload);
    out.close();
    return outPath;
}

void RedesignController::searchOpenSubtitles(const QString &query, const QString &langCode)
{
    if (query.trimmed().isEmpty())
    {
        emit openSubtitlesResults({}, qtr("Enter a title or episode query to search."));
        return;
    }
    if (!m_intf || m_shuttingDown->load())
        return;

    const QString cleanQuery = QString::fromUtf8(QUrl::toPercentEncoding(query.trimmed()));
    const QString cleanLang = langCode.isEmpty() ? QStringLiteral("eng") : langCode.toLower();
    const QString apiUrl = QStringLiteral("https://rest.opensubtitles.org/search/query-%1/sublanguageid-%2")
                               .arg(cleanQuery, cleanLang);

    const QPointer<RedesignController> owner(this);
    const std::shared_ptr<std::atomic_bool> shuttingDown = m_shuttingDown;
    vlc_object_t *intfObj = VLC_OBJECT(m_intf);

    m_bgPool.start([owner, shuttingDown, intfObj, apiUrl]() {
        if (shuttingDown->load())
            return;

        QVariantList results;
        QString error;

        vlc_interrupt *intr = vlc_interrupt_create();
        if (owner && intr)
        {
            QMutexLocker locker(&owner->m_interruptMutex);
            if (shuttingDown->load())
            {
                vlc_interrupt_destroy(intr);
                return;
            }
            owner->m_activeInterrupts.insert(intr);
        }

        vlc_interrupt *prev = intr ? vlc_interrupt_set(intr) : nullptr;
        const QByteArray urlUtf8 = apiUrl.toUtf8();
        stream_t *s = vlc_stream_NewURL(intfObj, urlUtf8.constData());
        if (!s)
        {
            error = qtr("Could not reach OpenSubtitles. Check internet connection or select from computer.");
        }
        else
        {
            QByteArray jsonBytes;
            char buf[8192];
            for (;;)
            {
                if (shuttingDown->load())
                    break;
                const ssize_t n = vlc_stream_Read(s, buf, sizeof(buf));
                if (n <= 0)
                    break;
                jsonBytes.append(buf, static_cast<int>(n));
                if (jsonBytes.size() > 4 * 1024 * 1024)
                    break;
            }
            vlc_stream_Delete(s);

            if (!shuttingDown->load())
            {
                const QJsonDocument doc = QJsonDocument::fromJson(jsonBytes);
                if (doc.isArray())
                {
                    const QJsonArray arr = doc.array();
                    for (int i = 0; i < arr.size() && i < 40; ++i)
                    {
                        const QJsonObject o = arr.at(i).toObject();
                        results.append(QVariantMap{
                            {QStringLiteral("fileName"), o.value(QStringLiteral("SubFileName")).toString()},
                            {QStringLiteral("language"), o.value(QStringLiteral("LanguageName")).toString()},
                            {QStringLiteral("downloadUrl"), o.value(QStringLiteral("SubDownloadLink")).toString()},
                            {QStringLiteral("downloads"), o.value(QStringLiteral("SubDownloadsCnt")).toString()}
                        });
                    }
                }
                else
                {
                    error = qtr("OpenSubtitles returned no structured matches.");
                }
            }
        }
        if (intr)
        {
            vlc_interrupt_set(prev);
            if (owner)
            {
                QMutexLocker locker(&owner->m_interruptMutex);
                owner->m_activeInterrupts.remove(intr);
            }
            vlc_interrupt_destroy(intr);
        }

        if (!owner || shuttingDown->load())
            return;
        QMetaObject::invokeMethod(owner.data(), [owner, results, error]() {
            if (owner && !owner->m_shuttingDown->load())
                emit owner->openSubtitlesResults(results, error);
        }, Qt::QueuedConnection);
    });
}

void RedesignController::attachSubtitleToMedia(const QString &mediaMrl, const QString &subPathOrUrl)
{
    if (subPathOrUrl.isEmpty() || m_shuttingDown->load())
        return;

    QString targetUri = subPathOrUrl;
    if (QFileInfo::exists(subPathOrUrl))
        targetUri = QUrl::fromLocalFile(subPathOrUrl).toString();

    if (!mediaMrl.isEmpty())
        getSettings()->setValue(QStringLiteral("SavedSubtitles/") + QString::number(qHash(mediaMrl)), subPathOrUrl);

    if (THEMIM && THEMIM->hasInput())
    {
        if (targetUri.startsWith(QLatin1String("http"), Qt::CaseInsensitive) && targetUri.endsWith(QLatin1String(".gz")))
        {
            if (!m_intf)
                return;
            const QPointer<RedesignController> owner(this);
            const std::shared_ptr<std::atomic_bool> shuttingDown = m_shuttingDown;
            vlc_object_t *intfObj = VLC_OBJECT(m_intf);
            m_bgPool.start([owner, shuttingDown, intfObj, mediaMrl, targetUri]() {
                if (shuttingDown->load())
                    return;
                vlc_interrupt *intr = vlc_interrupt_create();
                if (owner && intr)
                {
                    QMutexLocker locker(&owner->m_interruptMutex);
                    if (shuttingDown->load())
                    {
                        vlc_interrupt_destroy(intr);
                        return;
                    }
                    owner->m_activeInterrupts.insert(intr);
                }
                const QString downloaded = downloadToTempFile(intfObj, targetUri, true, intr, shuttingDown);
                if (intr)
                {
                    if (owner)
                    {
                        QMutexLocker locker(&owner->m_interruptMutex);
                        owner->m_activeInterrupts.remove(intr);
                    }
                    vlc_interrupt_destroy(intr);
                }
                if (!owner || shuttingDown->load())
                    return;
                const QString finalUri = downloaded.isEmpty() ? targetUri : QUrl::fromLocalFile(downloaded).toString();
                QMetaObject::invokeMethod(owner.data(), [owner, mediaMrl, finalUri]() {
                    if (!owner || owner->m_shuttingDown->load() || !owner->m_intf || !THEMIM || !THEMIM->hasInput())
                        return;
                    if (!mediaMrl.isEmpty())
                    {
                        if (input_item_t *cur = THEMIM->getInput())
                        {
                            if (char *uri = input_item_GetURI(cur))
                            {
                                const QString curMrl = QString::fromUtf8(uri);
                                free(uri);
                                if (curMrl != mediaMrl)
                                    return;
                            }
                        }
                    }
                    THEMIM->AddAssociatedMedia(SPU_ES, finalUri, true, true, false);
                    emit owner->presetsChanged();
                }, Qt::QueuedConnection);
            });
            return;
        }
        THEMIM->AddAssociatedMedia(SPU_ES, targetUri, true, true, false);
    }
    emit presetsChanged();
}

void RedesignController::saveBatchSubtitlePairs(const QVariantList &pairs)
{
    QString currentMrl;
    if (THEMIM && THEMIM->hasInput())
    {
        if (input_item_t *item = THEMIM->getInput())
        {
            if (char *uri = input_item_GetURI(item))
            {
                currentMrl = QString::fromUtf8(uri);
                free(uri);
            }
        }
    }

    for (const QVariant &v : pairs)
    {
        const QVariantMap row = v.toMap();
        const QString videoMrl = row.value(QStringLiteral("videoMrl")).toString();
        const QString subPath = row.value(QStringLiteral("subPath")).toString();
        if (videoMrl.isEmpty() || subPath.isEmpty())
            continue;
        getSettings()->setValue(QStringLiteral("SavedSubtitles/") + QString::number(qHash(videoMrl)), subPath);
        if (videoMrl == currentMrl)
            attachSubtitleToMedia(videoMrl, subPath);
    }
    emit presetsChanged();
}

QString RedesignController::pairedSubtitleForMedia(const QString &mediaMrl) const
{
    if (mediaMrl.isEmpty())
        return {};
    return getSettings()->value(QStringLiteral("SavedSubtitles/") + QString::number(qHash(mediaMrl))).toString();
}

QVariantList RedesignController::subtitlePresets() const
{
    QVariantList presets;
    presets.append(QVariantMap{
        {QStringLiteral("name"), QStringLiteral("Default Preset")},
        {QStringLiteral("font"), QStringLiteral("Arial")},
        {QStringLiteral("color"), QStringLiteral("#FFFFFF")},
        {QStringLiteral("outlineColor"), QStringLiteral("#000000")},
        {QStringLiteral("scale"), 100},
        {QStringLiteral("outlineThickness"), 4},
        {QStringLiteral("bgOpacity"), 0}
    });
    presets.append(QVariantMap{
        {QStringLiteral("name"), QStringLiteral("High Contrast Cinema")},
        {QStringLiteral("font"), QStringLiteral("Segoe UI")},
        {QStringLiteral("color"), QStringLiteral("#FFE680")},
        {QStringLiteral("outlineColor"), QStringLiteral("#000000")},
        {QStringLiteral("scale"), 115},
        {QStringLiteral("outlineThickness"), 4},
        {QStringLiteral("bgOpacity"), 128}
    });
    presets.append(QVariantMap{
        {QStringLiteral("name"), QStringLiteral("Anime Clean")},
        {QStringLiteral("font"), QStringLiteral("Trebuchet MS")},
        {QStringLiteral("color"), QStringLiteral("#FFFFFF")},
        {QStringLiteral("outlineColor"), QStringLiteral("#141414")},
        {QStringLiteral("scale"), 90},
        {QStringLiteral("outlineThickness"), 6},
        {QStringLiteral("bgOpacity"), 0}
    });

    QSettings *s = getSettings();
    s->beginGroup("SubtitlePresets");
    for (const QString &k : s->childGroups())
    {
        s->beginGroup(k);
        presets.append(QVariantMap{
            {QStringLiteral("name"), k},
            {QStringLiteral("font"), s->value("font", QStringLiteral("Arial")).toString()},
            {QStringLiteral("color"), s->value("color", QStringLiteral("#FFFFFF")).toString()},
            {QStringLiteral("outlineColor"), s->value("outlineColor", QStringLiteral("#000000")).toString()},
            {QStringLiteral("scale"), s->value("scale", 100).toInt()},
            {QStringLiteral("outlineThickness"), s->value("outlineThickness", 4).toInt()},
            {QStringLiteral("bgOpacity"), s->value("bgOpacity", 0).toInt()}
        });
        s->endGroup();
    }
    s->endGroup();
    return presets;
}

void RedesignController::applySubtitlePreset(const QString &name)
{
    const QVariantList list = subtitlePresets();
    for (const QVariant &v : list)
    {
        const QVariantMap m = v.toMap();
        if (m.value(QStringLiteral("name")).toString() == name)
        {
            setConfigString(QStringLiteral("freetype-font"), m.value(QStringLiteral("font")).toString());
            const QColor fc(m.value(QStringLiteral("color")).toString());
            const QColor oc(m.value(QStringLiteral("outlineColor")).toString());
            setConfigInt(QStringLiteral("freetype-color"), fc.rgb() & 0xFFFFFF);
            setConfigInt(QStringLiteral("freetype-outline-color"), oc.rgb() & 0xFFFFFF);
            setSubtitleScale(m.value(QStringLiteral("scale")).toInt());
            setConfigInt(QStringLiteral("freetype-outline-thickness"), m.value(QStringLiteral("outlineThickness")).toInt());
            setConfigInt(QStringLiteral("freetype-background-opacity"), m.value(QStringLiteral("bgOpacity")).toInt());
            setUiSetting(QStringLiteral("activeSubtitlePreset"), name);
            emit presetsChanged();
            return;
        }
    }
}

void RedesignController::saveSubtitlePreset(const QString &name)
{
    if (name.trimmed().isEmpty())
        return;
    QSettings *s = getSettings();
    s->beginGroup(QStringLiteral("SubtitlePresets/") + name.trimmed());
    s->setValue("font", getConfigString(QStringLiteral("freetype-font"), QStringLiteral("Arial")));
    s->setValue("color", QColor::fromRgb(static_cast<QRgb>(getConfigInt(QStringLiteral("freetype-color"), 0xFFFFFF))).name());
    s->setValue("outlineColor", QColor::fromRgb(static_cast<QRgb>(getConfigInt(QStringLiteral("freetype-outline-color"), 0))).name());
    s->setValue("scale", getConfigInt(QStringLiteral("sub-text-scale"), 100));
    s->setValue("outlineThickness", getConfigInt(QStringLiteral("freetype-outline-thickness"), 4));
    s->setValue("bgOpacity", getConfigInt(QStringLiteral("freetype-background-opacity"), 0));
    s->endGroup();
    setUiSetting(QStringLiteral("activeSubtitlePreset"), name.trimmed());
    emit presetsChanged();
}

QVariantList RedesignController::playerProfiles() const
{
    QVariantList out;
    const QStringList builtIn = {
        QStringLiteral("Default"), QStringLiteral("Movies"), QStringLiteral("Shows"),
        QStringLiteral("Music"), QStringLiteral("Work")
    };
    QSettings *s = getSettings();
    s->beginGroup("RedesignProfiles");
    const QStringList saved = s->childGroups();
    s->endGroup();

    QStringList all = builtIn;
    for (const QString &c : saved)
    {
        if (!all.contains(c))
            all.append(c);
    }
    for (const QString &name : all)
    {
        out.append(QVariantMap{
            {QStringLiteral("name"), name},
            {QStringLiteral("builtIn"), builtIn.contains(name)}
        });
    }
    return out;
}

void RedesignController::applyPlayerProfile(const QString &name)
{
    MainCtx *mi = MainCtx::getInstance();
    if (!mi)
        return;

    QSettings *s = getSettings();
    if (s->contains(QStringLiteral("RedesignProfiles/") + name + QStringLiteral("/toolbarProfile")))
    {
        const int idx = s->value(QStringLiteral("RedesignProfiles/") + name + QStringLiteral("/toolbarProfile"), 0).toInt();
        if (mi->controlbarProfileModel() && idx >= 0 && idx < mi->controlbarProfileModel()->rowCount())
            mi->controlbarProfileModel()->setSelectedProfile(idx);
        setSubTimelineEnabled(s->value(QStringLiteral("RedesignProfiles/") + name + QStringLiteral("/subTimeline"), false).toBool());
        setWaveformEnabled(s->value(QStringLiteral("RedesignProfiles/") + name + QStringLiteral("/waveform"), true).toBool());
    }
    else
    {
        // Built-in smart defaults matching Juxtopposed video workflows
        if (name == QLatin1String("Movies"))
        {
            setSubTimelineEnabled(true);
            setShowMetadataInPlayer(false);
        }
        else if (name == QLatin1String("Shows"))
        {
            setSubTimelineEnabled(true);
            setShowMetadataInPlayer(true);
        }
        else if (name == QLatin1String("Music"))
        {
            setWaveformEnabled(true);
            setShowMetadataInPlayer(true);
        }
        else if (name == QLatin1String("Work"))
        {
            setSubTimelineEnabled(false);
            setWaveformEnabled(false);
        }
    }
    mi->setActiveProfileName(name);
    emit profilesChanged();
}

void RedesignController::createPlayerProfile(const QString &name)
{
    if (name.trimmed().isEmpty())
        return;
    MainCtx *mi = MainCtx::getInstance();
    QSettings *s = getSettings();
    s->beginGroup(QStringLiteral("RedesignProfiles/") + name.trimmed());
    s->setValue("toolbarProfile", mi && mi->controlbarProfileModel() ? mi->controlbarProfileModel()->selectedProfile() : 0);
    s->setValue("subTimeline", m_subTimelineEnabled);
    s->setValue("waveform", m_waveformEnabled);
    s->endGroup();
    if (mi)
        mi->setActiveProfileName(name.trimmed());
    emit profilesChanged();
}

QVariantList RedesignController::savedStreamPlaylists() const
{
    QVariantList list;
    QSettings *s = getSettings();
    const int n = s->beginReadArray("RedesignStreamPlaylists");
    for (int i = 0; i < n; ++i)
    {
        s->setArrayIndex(i);
        list.append(QVariantMap{
            {QStringLiteral("name"), s->value("name").toString()},
            {QStringLiteral("urls"), s->value("urls").toStringList()}
        });
    }
    s->endArray();
    return list;
}

void RedesignController::addStreamPlaylist(const QString &name, const QStringList &urls)
{
    QVariantList existing = savedStreamPlaylists();
    existing.append(QVariantMap{
        {QStringLiteral("name"), name.trimmed().isEmpty() ? qtr("Network Playlist") : name.trimmed()},
        {QStringLiteral("urls"), urls}
    });
    QSettings *s = getSettings();
    s->beginWriteArray("RedesignStreamPlaylists");
    for (int i = 0; i < existing.size(); ++i)
    {
        s->setArrayIndex(i);
        const QVariantMap m = existing.at(i).toMap();
        s->setValue("name", m.value(QStringLiteral("name")));
        s->setValue("urls", m.value(QStringLiteral("urls")));
    }
    s->endArray();
    emit streamPlaylistsChanged();
}

void RedesignController::removeStreamPlaylist(int index)
{
    QVariantList existing = savedStreamPlaylists();
    if (index < 0 || index >= existing.size())
        return;
    existing.removeAt(index);
    QSettings *s = getSettings();
    s->beginWriteArray("RedesignStreamPlaylists");
    for (int i = 0; i < existing.size(); ++i)
    {
        s->setArrayIndex(i);
        const QVariantMap m = existing.at(i).toMap();
        s->setValue("name", m.value(QStringLiteral("name")));
        s->setValue("urls", m.value(QStringLiteral("urls")));
    }
    s->endArray();
    emit streamPlaylistsChanged();
}

QVariantList RedesignController::watchedUrls() const
{
    QVariantList out;
    const QStringList list = getSettings()->value("Redesign/watchedUrls").toStringList();
    for (const QString &s : list)
        out.append(s);
    return out;
}

bool RedesignController::isUrlWatched(const QString &mrl) const
{
    return getSettings()->value("Redesign/watchedUrls").toStringList().contains(mrl);
}

void RedesignController::setUrlWatched(const QString &mrl, bool watched)
{
    QStringList list = getSettings()->value("Redesign/watchedUrls").toStringList();
    if (watched && !list.contains(mrl))
        list.append(mrl);
    else if (!watched)
        list.removeAll(mrl);
    getSettings()->setValue("Redesign/watchedUrls", list);
    emit watchedStateChanged();
}

QVariantList RedesignController::pinnedSidebarItems() const
{
    QVariantList list;
    QSettings *s = getSettings();
    const int n = s->beginReadArray("RedesignPinnedItems");
    for (int i = 0; i < n; ++i)
    {
        s->setArrayIndex(i);
        list.append(QVariantMap{
            {QStringLiteral("title"), s->value("title").toString()},
            {QStringLiteral("path"), s->value("path").toString()},
            {QStringLiteral("kind"), s->value("kind").toString()}
        });
    }
    s->endArray();
    return list;
}

void RedesignController::addPinnedSidebarItem(const QString &title, const QString &path, const QString &kind)
{
    QVariantList items = pinnedSidebarItems();
    for (const QVariant &v : items)
    {
        if (v.toMap().value(QStringLiteral("path")).toString() == path)
            return;
    }
    items.append(QVariantMap{
        {QStringLiteral("title"), title},
        {QStringLiteral("path"), path},
        {QStringLiteral("kind"), kind}
    });
    QSettings *s = getSettings();
    s->beginWriteArray("RedesignPinnedItems");
    for (int i = 0; i < items.size(); ++i)
    {
        s->setArrayIndex(i);
        const QVariantMap m = items.at(i).toMap();
        s->setValue("title", m.value(QStringLiteral("title")));
        s->setValue("path", m.value(QStringLiteral("path")));
        s->setValue("kind", m.value(QStringLiteral("kind")));
    }
    s->endArray();
    emit pinnedItemsChanged();
}

void RedesignController::removePinnedSidebarItem(int index)
{
    QVariantList items = pinnedSidebarItems();
    if (index < 0 || index >= items.size())
        return;
    items.removeAt(index);
    QSettings *s = getSettings();
    s->beginWriteArray("RedesignPinnedItems");
    for (int i = 0; i < items.size(); ++i)
    {
        s->setArrayIndex(i);
        const QVariantMap m = items.at(i).toMap();
        s->setValue("title", m.value(QStringLiteral("title")));
        s->setValue("path", m.value(QStringLiteral("path")));
        s->setValue("kind", m.value(QStringLiteral("kind")));
    }
    s->endArray();
    emit pinnedItemsChanged();
}

QVariantList RedesignController::frequentFolders() const
{
    QVariantList list;
    QStringList paths = getSettings()->value("Redesign/frequentFolders").toStringList();
    if (paths.isEmpty())
    {
        const QString vids = defaultVideosFolder();
        if (!vids.isEmpty())
            paths.append(vids);
    }
    for (const QString &p : paths)
    {
        const QDir d(p);
        list.append(QVariantMap{
            {QStringLiteral("name"), d.dirName().isEmpty() ? p : d.dirName()},
            {QStringLiteral("path"), p}
        });
    }
    return list;
}

void RedesignController::recordFolderVisit(const QString &folderPath)
{
    if (folderPath.isEmpty())
        return;
    QStringList paths = getSettings()->value("Redesign/frequentFolders").toStringList();
    paths.removeAll(folderPath);
    paths.prepend(folderPath);
    while (paths.size() > 8)
        paths.removeLast();
    getSettings()->setValue("Redesign/frequentFolders", paths);
    emit pinnedItemsChanged();
}

QVariantList RedesignController::hotkeyEntries(const QString &search, const QString &field) const
{
    QVariantList rows;
    module_t *mainMod = module_get_main();
    if (!mainMod)
        return rows;

    unsigned confsize = 0;
    module_config_t *configs = module_config_get(mainMod, &confsize);

    QMap<QString, QString> globalMap;
    for (unsigned i = 0; i < confsize; ++i)
    {
        const module_config_t *it = configs + i;
        if (it->i_type == CONFIG_ITEM_KEY && strncmp(it->psz_name, "global-", 7) == 0)
            globalMap.insert(QString::fromLatin1(it->psz_name + 7), it->value.psz ? QString::fromUtf8(it->value.psz) : QString());
    }

    const QString q = search.trimmed();
    for (unsigned i = 0; i < confsize; ++i)
    {
        const module_config_t *it = configs + i;
        if (it->i_type != CONFIG_ITEM_KEY || strncmp(it->psz_name, "global-", 7) == 0)
            continue;

        const QString action = it->psz_text ? qfut(it->psz_text) : QString::fromLatin1(it->psz_name);
        const QString hotkey = it->value.psz ? QString::fromUtf8(it->value.psz) : QString();
        const QString globalKey = globalMap.value(QString::fromLatin1(it->psz_name));

        bool match = q.isEmpty();
        if (!match)
        {
            if (field == QLatin1String("action"))
                match = action.contains(q, Qt::CaseInsensitive);
            else if (field == QLatin1String("hotkey"))
                match = hotkey.contains(q, Qt::CaseInsensitive);
            else if (field == QLatin1String("global"))
                match = globalKey.contains(q, Qt::CaseInsensitive);
            else
                match = action.contains(q, Qt::CaseInsensitive)
                     || hotkey.contains(q, Qt::CaseInsensitive)
                     || globalKey.contains(q, Qt::CaseInsensitive);
        }

        if (match)
        {
            rows.append(QVariantMap{
                {QStringLiteral("configName"), QString::fromLatin1(it->psz_name)},
                {QStringLiteral("action"), action},
                {QStringLiteral("hotkey"), hotkey},
                {QStringLiteral("globalHotkey"), globalKey},
                {QStringLiteral("category"), categoryForActionName(it->psz_name)}
            });
        }
    }
    module_config_free(configs);
    return rows;
}

void RedesignController::setHotkeyBinding(const QString &configName, const QString &keySequence, bool isGlobal)
{
    const QString fullName = isGlobal ? (QStringLiteral("global-") + configName) : configName;
    config_PutPsz(fullName.toUtf8().constData(), keySequence.toUtf8().constData());
    config_SaveConfigFile(m_intf);
    emit hotkeysChanged();
}

QString RedesignController::formatKeyEvent(int key, int modifiers) const
{
    QKeyEvent ev(QEvent::KeyPress, key, Qt::KeyboardModifiers(modifiers));
    const int vlcKey = qtEventToVLCKey(&ev);
    return VLCKeyToString(vlcKey, false);
}

QVariantList RedesignController::extensionEntries() const
{
    QVariantList out;
    const QString appDir = QCoreApplication::applicationDirPath();
    const QStringList dirs = {
        appDir + QStringLiteral("/lua/extensions"),
        QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + QStringLiteral("/lua/extensions")
    };
    for (const QString &dPath : dirs)
    {
        const QDir d(dPath);
        if (!d.exists())
            continue;
        for (const QFileInfo &fi : d.entryInfoList({QStringLiteral("*.lua"), QStringLiteral("*.luac")}, QDir::Files))
        {
            out.append(QVariantMap{
                {QStringLiteral("name"), fi.completeBaseName()},
                {QStringLiteral("path"), fi.absoluteFilePath()},
                {QStringLiteral("enabled"), true}
            });
        }
    }
    return out;
}

void RedesignController::openVlcExtensionDialog()
{
    if (THEDP)
        THEDP->pluginDialog();
}

void RedesignController::openSettings(int categoryIndex) { emit openSettingsRequested(categoryIndex); }
void RedesignController::openClassicPreferences() { if (THEDP) THEDP->prefsDialog(); }
void RedesignController::openKeyboardShortcuts() { emit openKeyboardShortcutsRequested(); }
void RedesignController::openCustomizePlayer() { emit openCustomizePlayerRequested(); }
void RedesignController::openNetworkStreamDialog() { emit openNetworkStreamRequested(); }
void RedesignController::openNewPlaylistDialog() { emit openNewPlaylistRequested(); }
void RedesignController::openSubtitlesBatchDialog(int scope) { emit openSubtitlesBatchRequested(scope); }

void RedesignController::revealInExplorer(const QString &mrl) const
{
    QString local = mrl;
    const QUrl u(mrl);
    if (u.isLocalFile())
        local = u.toLocalFile();
    if (local.isEmpty())
        return;
#ifdef _WIN32
    const QString native = QDir::toNativeSeparators(local);
    QProcess::startDetached(QStringLiteral("explorer.exe"), {QStringLiteral("/select,"), native});
#else
    QDesktopServices::openUrl(QUrl::fromLocalFile(QFileInfo(local).absolutePath()));
#endif
}

QString RedesignController::defaultVideosFolder() const
{
    return QStandardPaths::writableLocation(QStandardPaths::MoviesLocation);
}

bool RedesignController::addMediaLibraryFolder(const QString &path)
{
    if (!m_intf || path.isEmpty())
        return false;
    vlc_medialibrary_t *ml = vlc_ml_instance_get(m_intf);
    if (!ml)
        return false;
    const QUrl url = QUrl::fromLocalFile(path);
    const QByteArray encoded = url.toString(QUrl::FullyEncoded).toUtf8();
    return vlc_ml_add_folder(ml, encoded.constData()) == VLC_SUCCESS;
}

QString RedesignController::defaultMusicFolder() const
{
    return QStandardPaths::writableLocation(QStandardPaths::MusicLocation);
}
