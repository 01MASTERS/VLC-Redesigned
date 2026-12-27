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

#ifndef VLC_QT_REDESIGN_CONTROLLER_HPP
#define VLC_QT_REDESIGN_CONTROLLER_HPP

#ifdef HAVE_CONFIG_H
# include "config.h"
#endif

#include "qt.hpp"
#include "util/singleton.hpp"

#include <QHash>
#include <QMutex>
#include <QObject>
#include <QPointer>
#include <QSet>
#include <QThreadPool>
#include <QVariantList>
#include <QVariantMap>
#include <QStringList>
#include <QTimer>
#include <QUrl>
#include <QQmlEngine>

#include <atomic>
#include <memory>

struct vlc_interrupt;
struct vlc_preparser_t;
struct vlc_preparser_req;

/**
 * Bridge exposing VLC core preferences, filters, equalizer presets,
 * live seekbar frame thumbnails, subtitle cue timelines, waveform analysis,
 * hotkeys, profiles, and modal triggers to QML.
 */
class RedesignController : public QObject, public QMLSingleton<RedesignController>
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Redesign)
    QML_SINGLETON

    friend class QMLSingleton<RedesignController>;

    Q_PROPERTY(QString seekThumbnailUrl READ seekThumbnailUrl NOTIFY seekThumbnailReady FINAL)
    Q_PROPERTY(double seekThumbnailPos READ seekThumbnailPos NOTIFY seekThumbnailReady FINAL)
    Q_PROPERTY(int sleepMinutesRemaining READ sleepMinutesRemaining NOTIFY sleepTimerChanged FINAL)
    Q_PROPERTY(bool subTimelineEnabled READ subTimelineEnabled WRITE setSubTimelineEnabled NOTIFY uiPrefsChanged FINAL)
    Q_PROPERTY(bool waveformEnabled READ waveformEnabled WRITE setWaveformEnabled NOTIFY uiPrefsChanged FINAL)
    Q_PROPERTY(bool showMetadataInPlayer READ showMetadataInPlayer WRITE setShowMetadataInPlayer NOTIFY uiPrefsChanged FINAL)
    Q_PROPERTY(bool shortcutOsdEnabled READ shortcutOsdEnabled WRITE setShortcutOsdEnabled NOTIFY uiPrefsChanged FINAL)
    Q_PROPERTY(bool developerMode READ developerMode WRITE setDeveloperMode NOTIFY uiPrefsChanged FINAL)
    Q_PROPERTY(bool subTimingModified READ subTimingModified NOTIFY subTimingModifiedChanged FINAL)
    Q_PROPERTY(QVariantList watchedUrls READ watchedUrls NOTIFY watchedStateChanged FINAL)

public:
    explicit RedesignController(qt_intf_t *intf, QObject *parent = nullptr);
    ~RedesignController() override;

    QString seekThumbnailUrl() const { return m_seekThumbUrl; }
    double seekThumbnailPos() const { return m_seekThumbPos; }
    int sleepMinutesRemaining() const { return m_sleepMinutesRemaining; }
    bool subTimelineEnabled() const { return m_subTimelineEnabled; }
    bool waveformEnabled() const { return m_waveformEnabled; }
    bool showMetadataInPlayer() const { return m_showMetadataInPlayer; }
    bool shortcutOsdEnabled() const { return m_shortcutOsdEnabled; }
    bool developerMode() const { return m_developerMode; }
    bool subTimingModified() const { return m_subTimingModified; }
    QVariantList watchedUrls() const;

    void setSubTimelineEnabled(bool enabled);
    void setWaveformEnabled(bool enabled);
    void setShowMetadataInPlayer(bool enabled);
    void setShortcutOsdEnabled(bool enabled);
    void setDeveloperMode(bool enabled);

    // Core config accessors (persisted via config_Put* and synced live where applicable)
    Q_INVOKABLE bool getConfigBool(const QString &key, bool fallback = false) const;
    Q_INVOKABLE void setConfigBool(const QString &key, bool val, const QString &liveVar = {});
    Q_INVOKABLE int getConfigInt(const QString &key, int fallback = 0) const;
    Q_INVOKABLE void setConfigInt(const QString &key, int val, const QString &liveVar = {});
    Q_INVOKABLE double getConfigFloat(const QString &key, double fallback = 0.0) const;
    Q_INVOKABLE void setConfigFloat(const QString &key, double val, const QString &liveVar = {});
    Q_INVOKABLE QString getConfigString(const QString &key, const QString &fallback = {}) const;
    Q_INVOKABLE void setConfigString(const QString &key, const QString &val, const QString &liveVar = {});
    Q_INVOKABLE QVariantList getConfigChoices(const QString &key) const;
    Q_INVOKABLE QVariantList getModuleChoices(const QString &capability) const;
    // any option type, as text
    Q_INVOKABLE QString getConfigText(const QString &key) const;
    Q_INVOKABLE void setConfigText(const QString &key, const QString &val);
    Q_INVOKABLE QString getConfigHelp(const QString &key) const;
    Q_INVOKABLE void setSubtitleScale(int percent);
    Q_INVOKABLE void saveConfig();
    Q_INVOKABLE void resetPreferences();

    // UI settings persisted cleanly under Redesign/*
    Q_INVOKABLE QVariant getUiSetting(const QString &key, const QVariant &fallback = {}) const;
    Q_INVOKABLE void setUiSetting(const QString &key, const QVariant &val);

    // Video & Audio filter helpers
    Q_INVOKABLE bool isVideoFilterEnabled(const QString &filterName) const;
    Q_INVOKABLE void setVideoFilterEnabled(const QString &filterName, bool enabled);
    Q_INVOKABLE int videoFlipMode() const;
    Q_INVOKABLE void setVideoFlipMode(int mode);
    Q_INVOKABLE int videoRotateDegrees() const;
    Q_INVOKABLE void setVideoRotateDegrees(int degrees);

    Q_INVOKABLE bool isAudioFilterEnabled(const QString &filterName) const;
    Q_INVOKABLE void setAudioFilterEnabled(const QString &filterName, bool enabled);
    Q_INVOKABLE QVariantList eqPresets() const;
    Q_INVOKABLE int currentEqPresetIndex() const;
    Q_INVOKABLE void applyEqPreset(int presetIndex);
    Q_INVOKABLE QVariantList eqBands() const;
    Q_INVOKABLE void setEqBand(int bandIndex, double dbValue);
    Q_INVOKABLE double eqPreamp() const;
    Q_INVOKABLE void setEqPreamp(double dbValue);
    Q_INVOKABLE bool eqTwoPass() const;
    Q_INVOKABLE void setEqTwoPass(bool enabled);
    Q_INVOKABLE void testAudioOutput();

    // Sleep timer
    Q_INVOKABLE void setSleepTimerMinutes(int minutes);

    // Seekbar hover thumbnail + subtitle cues + waveform
    Q_INVOKABLE void requestSeekThumbnail(double posRatio);
    Q_INVOKABLE QVariantList getSubtitleCuesForMedia(const QString &mediaMrl, double durationMs);
    Q_INVOKABLE QVariantList getWaveformBars(const QString &mediaMrl, int barCount = 96);
    Q_INVOKABLE void markSubtitleTimingModified(bool modified);

    // Subtitles batch pairing + OpenSubtitles search/download
    Q_INVOKABLE QString browseDirectory(const QString &title, const QString &initialPath = {}) const;
    Q_INVOKABLE QStringList browseFiles(const QString &title, const QString &filter, const QString &initialPath = {}) const;
    Q_INVOKABLE QString fileUrl(const QString &path) const { return QUrl::fromLocalFile(path).toString(); }
    Q_INVOKABLE QString parentFolderPath(const QString &mrl) const;
    Q_INVOKABLE QString folderDisplayName(const QString &mrl) const;
    Q_INVOKABLE QVariantList folderBreadcrumbs(const QString &mrl) const;
    Q_INVOKABLE QVariantList listFolderVideosAndSubtitles(const QString &folderPath) const;
    Q_INVOKABLE QVariantList listLocalFolderItems(const QString &folderPath, bool videosOnly = false, bool audioOnly = false) const;
    Q_INVOKABLE void requestFolderDetails(const QString &folder, const QStringList &mrls);
    Q_INVOKABLE void searchOpenSubtitles(const QString &query, const QString &langCode = QStringLiteral("eng"));
    Q_INVOKABLE void attachSubtitleToMedia(const QString &mediaMrl, const QString &subPathOrUrl);
    Q_INVOKABLE void saveBatchSubtitlePairs(const QVariantList &pairs);
    Q_INVOKABLE QString pairedSubtitleForMedia(const QString &mediaMrl) const;

    // Presets, Profiles, Stream Playlists, Watched & Favorites & Pins
    Q_INVOKABLE QVariantList subtitlePresets() const;
    Q_INVOKABLE void applySubtitlePreset(const QString &name);
    Q_INVOKABLE void saveSubtitlePreset(const QString &name);

    Q_INVOKABLE QVariantList playerProfiles() const;
    Q_INVOKABLE void applyPlayerProfile(const QString &name);
    Q_INVOKABLE void createPlayerProfile(const QString &name);

    Q_INVOKABLE QVariantList savedStreamPlaylists() const;
    Q_INVOKABLE void addStreamPlaylist(const QString &name, const QStringList &urls);
    Q_INVOKABLE void removeStreamPlaylist(int index);

    Q_INVOKABLE bool isUrlWatched(const QString &mrl) const;
    Q_INVOKABLE void setUrlWatched(const QString &mrl, bool watched);
    Q_INVOKABLE QVariantList pinnedSidebarItems() const;
    Q_INVOKABLE void addPinnedSidebarItem(const QString &title, const QString &path, const QString &kind);
    Q_INVOKABLE void removePinnedSidebarItem(int index);
    Q_INVOKABLE QVariantList frequentFolders() const;
    Q_INVOKABLE void recordFolderVisit(const QString &folderPath);

    // Hotkeys & Extensions
    Q_INVOKABLE QVariantList hotkeyEntries(const QString &search = {}, const QString &field = QStringLiteral("all")) const;
    Q_INVOKABLE void setHotkeyBinding(const QString &configName, const QString &keySequence, bool isGlobal);
    Q_INVOKABLE QString formatKeyEvent(int key, int modifiers) const;
    Q_INVOKABLE QVariantList extensionEntries() const;
    Q_INVOKABLE void openVlcExtensionDialog();

    // Modal launchers for QML dialogs
    Q_INVOKABLE void openSettings(int categoryIndex = 0);
    Q_INVOKABLE void openClassicPreferences();
    Q_INVOKABLE void openKeyboardShortcuts();
    Q_INVOKABLE void openCustomizePlayer();
    Q_INVOKABLE void openNetworkStreamDialog();
    Q_INVOKABLE void openNewPlaylistDialog();
    Q_INVOKABLE void openSubtitlesBatchDialog(int scope = 0);

    // System helpers
    Q_INVOKABLE void revealInExplorer(const QString &mrl) const;
    Q_INVOKABLE bool addMediaLibraryFolder(const QString &path);
    Q_INVOKABLE QString defaultVideosFolder() const;
    Q_INVOKABLE QString defaultMusicFolder() const;

signals:
    void seekThumbnailReady(const QString &url, double posRatio);
    void waveformReady(const QString &mediaMrl, const QVariantList &bars);
    void openSubtitlesResults(const QVariantList &results, const QString &error);
    void folderDetailsReady(const QString &folder, const QVariantMap &details);
    void sleepTimerChanged();
    void uiPrefsChanged();
    void subTimingModifiedChanged();
    void watchedStateChanged();
    void presetsChanged();
    void profilesChanged();
    void streamPlaylistsChanged();
    void pinnedItemsChanged();
    void hotkeysChanged();
    void filterStateChanged();

    void openSettingsRequested(int categoryIndex);
    void openKeyboardShortcutsRequested();
    void openCustomizePlayerRequested();
    void openNetworkStreamRequested();
    void openNewPlaylistRequested();
    void openSubtitlesBatchRequested(int scope);

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private slots:
    void dispatchSeekThumbnail();

private:
    static void onThumbnailCompleted(vlc_preparser_req *req, int status,
                                     const bool *resultArray, size_t resultCount, void *data);

    QString changeColonFilterString(const char *filterVar, const char *filterName, bool add) const;
    void applyColonFilterLive(const char *filterVar, const QString &value) const;
    void ensurePreparser();
    static QString downloadToTempFile(vlc_object_t *obj, const QString &url, bool gunzip,
                                      vlc_interrupt *interrupt, const std::shared_ptr<std::atomic_bool> &shuttingDown);

    qt_intf_t *m_intf = nullptr;
    vlc_preparser_t *m_thumbPreparser = nullptr;
    vlc_preparser_req *m_activeThumbReq = nullptr;
    quint64 m_activeThumbId = 0;
    quint64 m_nextThumbId = 0;
    QTimer m_thumbDebounceTimer;
    double m_pendingThumbPos = -1.0;
    QString m_pendingThumbMrl;
    QString m_seekThumbUrl;
    double m_seekThumbPos = 0.0;
    int m_seekThumbSeq = 0;

    QThreadPool m_bgPool;
    std::shared_ptr<std::atomic_bool> m_shuttingDown;
    QMutex m_interruptMutex;
    QSet<vlc_interrupt *> m_activeInterrupts;
    QHash<QString, QVariantList> m_waveformCache;
    QSet<QString> m_waveformInFlight;

    QTimer m_sleepTimer;
    int m_sleepMinutesRemaining = 0;

    bool m_subTimelineEnabled = false;
    bool m_waveformEnabled = false;
    bool m_showMetadataInPlayer = true;
    bool m_shortcutOsdEnabled = true;
    bool m_developerMode = false;
    bool m_subTimingModified = false;
};

#endif // VLC_QT_REDESIGN_CONTROLLER_HPP
