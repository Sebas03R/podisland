#!/usr/bin/env python3
"""Local LibrePods patches (applied from PKGBUILD prepare()).

1. Prefer AAC over SBC/SBC-XQ: SBC stutters while AirPods hold two links (PC + iPhone).
2. Export live state to $XDG_RUNTIME_DIR/librepods/state.json for the Omarchy island:
   battery, charging, in-ear, lid (from BLE adverts), noise mode and the AirPods'
   current audio owner (AAP opcode 0x000E carries the owner's BT address).
"""
import sys
from pathlib import Path

root = Path(sys.argv[1])


def sub(path, old, new, count=1):
    p = root / path
    s = p.read_text()
    if new in s:
        return
    if old not in s:
        sys.exit(f"patch anchor not found in {path}: {old[:60]!r}")
    p.write_text(s.replace(old, new, count))


# 1. AAC first
sub("media/mediacontroller.cpp",
    '{"a2dp-sink-sbc_xq", "a2dp-sink-sbc", "a2dp-sink"}',
    '{"a2dp-sink", "a2dp-sink-sbc_xq", "a2dp-sink-sbc"}')

# 2. state export
sub("main.cpp", '#include "systemsleepmonitor.hpp"\n', '''#include "systemsleepmonitor.hpp"
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QTimer>
''')

sub("main.cpp",
    "        connect(m_bleManager, &BleManager::deviceFound, this, &AirPodsTrayApp::bleDeviceFound);\n",
    """        connect(m_bleManager, &BleManager::deviceFound, this, &AirPodsTrayApp::bleDeviceFound);
        m_stateTimer = new QTimer(this);
        m_stateTimer->setSingleShot(true);
        m_stateTimer->setInterval(60);
        connect(m_stateTimer, &QTimer::timeout, this, [this] { writeStateFile(); });
        connect(m_deviceInfo->getBattery(), &Battery::batteryStatusChanged, this, [this] { scheduleStateWrite(); });
        connect(m_deviceInfo, &DeviceInfo::primaryChanged, this, [this] { scheduleStateWrite(); });
        connect(m_deviceInfo, &DeviceInfo::noiseControlModeChangedInt, this, [this] { scheduleStateWrite(); });
        connect(m_deviceInfo, &DeviceInfo::modelChanged, this, [this] { scheduleStateWrite(); });
        connect(this, &AirPodsTrayApp::airPodsStatusChanged, this, [this] { scheduleStateWrite(); });
""")

sub("main.cpp",
    """            m_deviceInfo->getEarDetection()->overrideEarDetectionStatus(device.isPrimaryInEar, device.isSecondaryInEar);
        }
    }
""",
    """            m_deviceInfo->getEarDetection()->overrideEarDetectionStatus(device.isPrimaryInEar, device.isSecondaryInEar);
            if (device.lidState != BleInfo::LidState::UNKNOWN) {
                m_bleLid = device.lidState == BleInfo::LidState::OPEN ? QStringLiteral("open") : QStringLiteral("closed");
                m_bleLidCounter = device.lidOpenCounter;
            }
            m_bleBothInCase = device.areBothPodsInCase;
            m_bleOneInCase = device.isOnePodInCase;
            m_bleSeenMs = QDateTime::currentMSecsSinceEpoch();
            scheduleStateWrite();
        }
    }

    void scheduleStateWrite() { if (m_stateTimer) m_stateTimer->start(); }

    void writeStateFile()
    {
        const QString dir = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation) + "/librepods";
        QDir().mkpath(dir);
        Battery *b = m_deviceInfo->getBattery();
        auto comp = [](bool avail, int level, bool charging) {
            return QJsonObject{{"available", avail}, {"level", avail ? level : -1}, {"charging", charging}};
        };
        QJsonObject st{
            {"connected", areAirpodsConnected()},
            {"address", m_deviceInfo->bluetoothAddress()},
            {"name", m_deviceInfo->deviceName()},
            {"model", static_cast<int>(m_deviceInfo->model())},
            {"noiseMode", m_deviceInfo->noiseControlModeInt()},
            {"left", comp(b->isLeftPodAvailable(), b->getLeftPodLevel(), b->isLeftPodCharging())},
            {"right", comp(b->isRightPodAvailable(), b->getRightPodLevel(), b->isRightPodCharging())},
            {"case", comp(b->isCaseAvailable(), b->getCaseLevel(), b->isCaseCharging())},
            {"leftInEar", m_deviceInfo->isLeftPodInEar()},
            {"rightInEar", m_deviceInfo->isRightPodInEar()},
            {"lid", m_bleLid},
            {"lidCounter", m_bleLidCounter},
            {"bothInCase", m_bleBothInCase},
            {"oneInCase", m_bleOneInCase},
            {"bleSeenMs", m_bleSeenMs},
            {"audioOwner", m_audioOwner},
            {"audioOwnerIsSelf", !m_audioOwner.isEmpty() && m_audioOwner.compare(QBluetoothLocalDevice().address().toString(), Qt::CaseInsensitive) == 0},
            {"audioOwnerMs", m_audioOwnerMs},
            {"ts", QDateTime::currentMSecsSinceEpoch()},
        };
        QFile f(dir + "/state.json");
        if (f.open(QIODevice::WriteOnly | QIODevice::Truncate))
            f.write(QJsonDocument(st).toJson(QJsonDocument::Compact) + "\\n");
    }
""")

sub("main.cpp",
    """        else
        {
            LOG_DEBUG("Unrecognized packet format: " << data.toHex());""",
    """        else if (data.size() >= 12 && data.startsWith(QByteArray::fromHex("040004000e00")))
        {
            // Audio source owner: 6-byte BT address, little-endian; all zero = nobody.
            QStringList parts;
            bool zero = true;
            for (int i = 11; i >= 6; --i) {
                parts << QString("%1").arg(static_cast<quint8>(data[i]), 2, 16, QChar('0')).toUpper();
                if (data[i] != 0) zero = false;
            }
            m_audioOwner = zero ? QString() : parts.join(":");
            m_audioOwnerMs = QDateTime::currentMSecsSinceEpoch();
            LOG_INFO("Audio owner: " << (zero ? QStringLiteral("none") : m_audioOwner));
            scheduleStateWrite();
        }
        else
        {
            LOG_DEBUG("Unrecognized packet format: " << data.toHex());""")

sub("main.cpp",
    "    QString m_phoneMacStatus;\n};",
    """    QString m_phoneMacStatus;
    QTimer *m_stateTimer = nullptr;
    QString m_bleLid = QStringLiteral("unknown");
    int m_bleLidCounter = -1;
    bool m_bleBothInCase = false;
    bool m_bleOneInCase = false;
    qint64 m_bleSeenMs = 0;
    QString m_audioOwner;
    qint64 m_audioOwnerMs = 0;
};""")
# 3. React to every BLE advert, not just the first sighting: with continuous
#    scanning Qt reports later adverts of a known device via deviceUpdated,
#    which upstream never connects — lid-open adverts arrived seconds late.
sub("ble/blemanager.cpp",
    """    connect(discoveryAgent, &QBluetoothDeviceDiscoveryAgent::deviceDiscovered,
            this, &BleManager::onDeviceDiscovered);""",
    """    connect(discoveryAgent, &QBluetoothDeviceDiscoveryAgent::deviceDiscovered,
            this, &BleManager::onDeviceDiscovered);
    connect(discoveryAgent, &QBluetoothDeviceDiscoveryAgent::deviceUpdated,
            this, [this](const QBluetoothDeviceInfo &info, QBluetoothDeviceInfo::Fields fields) {
                if (fields & QBluetoothDeviceInfo::Field::ManufacturerData) onDeviceDiscovered(info);
            });""")

# 4. Write the state file without the 60 ms debounce for lid changes.
sub("main.cpp",
    """            if (device.lidState != BleInfo::LidState::UNKNOWN) {
                m_bleLid = device.lidState == BleInfo::LidState::OPEN ? QStringLiteral("open") : QStringLiteral("closed");
                m_bleLidCounter = device.lidOpenCounter;
            }""",
    """            if (device.lidState != BleInfo::LidState::UNKNOWN) {
                const QString lid = device.lidState == BleInfo::LidState::OPEN ? QStringLiteral("open") : QStringLiteral("closed");
                const bool lidChanged = lid != m_bleLid || device.lidOpenCounter != m_bleLidCounter;
                m_bleLid = lid;
                m_bleLidCounter = device.lidOpenCounter;
                if (lidChanged) { m_bleSeenMs = QDateTime::currentMSecsSinceEpoch(); writeStateFile(); }
            }""")
# 5. More local-socket commands for the Omarchy island's AirPods panel, and
#    export those settings in state.json.
sub("main.cpp",
    """            else
            {
                LOG_ERROR("Unknown message received: " << msg);""",
    """            else if (msg == "ca:on" || msg == "ca:off") {
                trayApp->setConversationalAwareness(msg == "ca:on");
            }
            else if (msg == "onebud:on" || msg == "onebud:off") {
                trayApp->setOneBudANCMode(msg == "onebud:on");
            }
            else if (msg.startsWith("adaptive:")) {
                bool ok = false; int level = msg.mid(9).toInt(&ok);
                if (ok) trayApp->setAdaptiveNoiseLevel(qBound(0, level, 100));
            }
            else if (msg.startsWith("ear:")) {
                bool ok = false; int b = msg.mid(4).toInt(&ok);
                if (ok && b >= 0 && b <= 2) trayApp->setEarDetectionBehavior(b);
            }
            else
            {
                LOG_ERROR("Unknown message received: " << msg);""")
sub("main.cpp",
    """            {"noiseMode", m_deviceInfo->noiseControlModeInt()},""",
    """            {"noiseMode", m_deviceInfo->noiseControlModeInt()},
            {"conversationalAwareness", m_deviceInfo->conversationalAwareness()},
            {"adaptiveLevel", m_deviceInfo->adaptiveNoiseLevel()},
            {"oneBudANC", m_deviceInfo->oneBudANCMode()},
            {"earBehavior", static_cast<int>(mediaController ? mediaController->getEarDetectionBehavior() : 0)},""")
sub("main.cpp",
    """        connect(m_deviceInfo, &DeviceInfo::modelChanged, this, [this] { scheduleStateWrite(); });""",
    """        connect(m_deviceInfo, &DeviceInfo::modelChanged, this, [this] { scheduleStateWrite(); });
        connect(m_deviceInfo, &DeviceInfo::conversationalAwarenessChanged, this, [this] { scheduleStateWrite(); });
        connect(m_deviceInfo, &DeviceInfo::adaptiveNoiseLevelChanged, this, [this] { scheduleStateWrite(); });
        connect(m_deviceInfo, &DeviceInfo::oneBudANCModeChanged, this, [this] { scheduleStateWrite(); });
        connect(this, &AirPodsTrayApp::earDetectionBehaviorChanged, this, [this] { scheduleStateWrite(); });""")
# 6. Reconnect reliably: remember the last AirPods address (upstream clears it
#    on disconnect, so "Forcing connection" ran `bluetoothctl connect` with an
#    empty address and blocked 30 s), connect asynchronously, and try as soon
#    as a BLE advert says the case lid opened (iPhone-like: open → connected).
sub("main.cpp",
    """        localSocket->connectToService(device.address(), QBluetoothUuid("74ec2172-0bad-4d01-8f77-997b2be0722a"));
        m_deviceInfo->setBluetoothAddress(device.address().toString());""",
    """        localSocket->connectToService(device.address(), QBluetoothUuid("74ec2172-0bad-4d01-8f77-997b2be0722a"));
        m_deviceInfo->setBluetoothAddress(device.address().toString());
        m_settings->setValue("bluetooth/lastAddress", device.address().toString());""")
sub("main.cpp",
    """        if (force) {
            LOG_INFO("Forcing connection to AirPods");
            QProcess process;
            process.start("bluetoothctl", QStringList() << "connect" << m_deviceInfo->bluetoothAddress());
            process.waitForFinished();
            QString output = process.readAllStandardOutput().trimmed();
            LOG_INFO("Bluetoothctl output: " << output);
        }""",
    """        if (force) {
            QString addr = m_deviceInfo->bluetoothAddress();
            if (addr.isEmpty()) addr = m_settings->value("bluetooth/lastAddress").toString();
            if (addr.isEmpty()) { LOG_WARN("No known AirPods address to connect to"); return; }
            if (QDateTime::currentMSecsSinceEpoch() - m_lastForceMs < 8000) return;
            m_lastForceMs = QDateTime::currentMSecsSinceEpoch();
            LOG_INFO("Forcing connection to AirPods " << addr);
            QProcess::startDetached("bluetoothctl", QStringList() << "--timeout" << "10" << "connect" << addr);
            // BluetoothMonitor reports the BlueZ connection; also re-check shortly
            QTimer::singleShot(3500, this, [this] { if (!areAirpodsConnected()) monitor->checkAlreadyConnectedDevices(); });
            return;
        }""")
sub("main.cpp",
    """                if (lidChanged) { m_bleSeenMs = QDateTime::currentMSecsSinceEpoch(); writeStateFile(); }""",
    """                if (lidChanged) {
                    m_bleSeenMs = QDateTime::currentMSecsSinceEpoch(); writeStateFile();
                    if (lid == QStringLiteral("open") && !areAirpodsConnected()) connectToAirPods(true);
                }""")
sub("main.cpp",
    """    qint64 m_audioOwnerMs = 0;
};""",
    """    qint64 m_audioOwnerMs = 0;
    qint64 m_lastForceMs = 0;
};""")
# 7. "Nearby": the case keeps advertising (proximity pairing, IRK-resolvable)
#    even closed. Forward every BLE update (RSSI too: a closed case repeats
#    the same payload, so ManufacturerData alone never fires again), but only
#    rewrite state.json when something visible changed, or every 10 s as a
#    presence heartbeat (bleSeenMs) so the shell can tell when they left.
sub("ble/blemanager.cpp",
    """                if (fields & QBluetoothDeviceInfo::Field::ManufacturerData) onDeviceDiscovered(info);""",
    """                if (fields.testFlag(QBluetoothDeviceInfo::Field::ManufacturerData) || fields.testFlag(QBluetoothDeviceInfo::Field::RSSI)) onDeviceDiscovered(info);""")
sub("main.cpp",
    """            m_bleBothInCase = device.areBothPodsInCase;
            m_bleOneInCase = device.isOnePodInCase;
            m_bleSeenMs = QDateTime::currentMSecsSinceEpoch();
            scheduleStateWrite();""",
    """            m_bleBothInCase = device.areBothPodsInCase;
            m_bleOneInCase = device.isOnePodInCase;
            const qint64 now = QDateTime::currentMSecsSinceEpoch();
            m_bleSeenMs = now;
            Battery *bb = m_deviceInfo->getBattery();
            auto st = [bb](Battery::Component c) {
                auto s = bb->getState(c);
                return QString::number(s.level) + (s.status == Battery::BatteryStatus::Charging ? "c" : "");
            };
            const QString sig = m_bleLid + QString::number(m_bleLidCounter) + (m_bleBothInCase ? "B" : "") + (m_bleOneInCase ? "O" : "")
                + st(Battery::Component::Left) + "/" + st(Battery::Component::Right) + "/" + st(Battery::Component::Case);
            if (sig != m_bleSig || now - m_bleWrittenMs > 10000) {
                m_bleSig = sig;
                m_bleWrittenMs = now;
                scheduleStateWrite();
            }""")
sub("main.cpp",
    """    qint64 m_lastForceMs = 0;
};""",
    """    qint64 m_lastForceMs = 0;
    QString m_bleSig;
    qint64 m_bleWrittenMs = 0;
};""")
# 8. Audio ownership for multipoint with the iPhone. The AirPods only route the
#    iPhone's audio once the PC says it no longer owns the connection (control
#    command 0x06 "owns connection", as LibrePods Android does on hand-off).
#    Socket commands "own:1" / "own:0" (sent by ~/.local/bin/bt-audio-share when
#    the PC starts / stops playing); the AirPods' own 0x06 updates are logged.
sub("main.cpp",
    """    void setOneBudANCMode(bool enabled)
    {""",
    """    void setOwnsConnection(bool owns)
    {
        LOG_INFO("Setting owns connection: " << (owns ? 1 : 0));
        writePacketToSocket(ControlCommand::createCommand(0x06, owns ? 0x01 : 0x00),
                            "Owns connection packet written: ");
    }

    void setOneBudANCMode(bool enabled)
    {""")
sub("main.cpp",
    """            else if (msg.startsWith("ear:")) {""",
    """            else if (msg == "own:1" || msg == "own:0") {
                trayApp->setOwnsConnection(msg == "own:1");
            }
            else if (msg.startsWith("ear:")) {""")
sub("main.cpp",
    """        else if (data.size() >= 12 && data.startsWith(QByteArray::fromHex("040004000e00")))""",
    """        else if (data.size() >= 8 && data.startsWith(QByteArray::fromHex("0400040009000"
                                                                         "6")))
        {
            LOG_INFO("AirPods owns-connection update: " << static_cast<int>(static_cast<quint8>(data.at(7))));
        }
        else if (data.size() >= 12 && data.startsWith(QByteArray::fromHex("040004000e00")))""")
# 9. Proper Apple-style hand-off ("smart routing", AAP opcodes 0x10/0x11), ported
#    from LibrePods Android (AACPManager.kt). Taking the audio from the iPhone
#    without it made the AirPods drop the iPhone altogether.
#    - socket "takeover": owns=1 + media info + "show nearby UI" + Hijackv2
#      request to the device that last owned the audio (the iPhone), so it
#      shows "moved" and stays connected.
#    - an incoming smart-routing message asking us to set ownership to false
#      (the iPhone taking the audio back): owns=0, pause local media, drop A2DP.
sub("main.cpp",
    """    void setOwnsConnection(bool owns)
    {""",
    """    static QByteArray macReversed(const QString &mac)
    {
        QByteArray b;
        const QStringList parts = mac.split(':');
        for (int i = parts.size() - 1; i >= 0; --i) b.append(static_cast<char>(parts[i].toUInt(nullptr, 16)));
        return b;
    }
    static QByteArray smartRouting(const QString &target, const QByteArray &body, int size)
    {
        QByteArray b = macReversed(target) + body;
        if (b.size() < size) b.append(QByteArray(size - b.size(), '\\0'));
        return QByteArray::fromHex("040004001000") + b;
    }
    void takeOverAudio()
    {
        setOwnsConnection(true);
        if (m_remoteOwner.isEmpty()) { LOG_INFO("Take over: no other device to notify"); return; }
        const QString self = QBluetoothLocalDevice().address().toString().toUpper();
        const QString target = m_remoteOwner;
        LOG_INFO("Take over: notifying " << target << " (self " << self << ")");
        QByteArray media = QByteArray::fromHex("820001E54A") + "PlayingApp" + QByteArray::fromHex("56") + "com.google.ios.youtube"
            + QByteArray::fromHex("52") + "HostStreamingState" + QByteArray::fromHex("42") + "NO"
            + QByteArray::fromHex("49") + "btAddress" + QByteArray::fromHex("51") + self.toLatin1()
            + "btName" + QByteArray::fromHex("47") + "Android" + QByteArray::fromHex("58") + "otherDevice"
            + "AudioCategory" + QByteArray::fromHex("312D01");
        writePacketToSocket(smartRouting(target, media, 138), "Smart routing media info written: ");
        QByteArray ui = QByteArray::fromHex("7E0001E65B") + "SmartRoutingKeyShowNearbyUI" + QByteArray::fromHex("014A") + "localscore"
            + QByteArray::fromHex("312D0146") + "reasonHhijackv2" + QByteArray::fromHex("51") + "audioRoutingScore"
            + QByteArray::fromHex("A25F") + "audioRoutingSetOwnershipToFalse" + QByteArray::fromHex("014B") + "remotescore"
            + QByteArray::fromHex("A2");
        writePacketToSocket(smartRouting(target, ui, 134), "Smart routing show UI written: ");
        QByteArray hijack = QByteArray::fromHex("620001E54A") + "localscore" + QByteArray::fromHex("306446") + "reason"
            + QByteArray::fromHex("48") + "Hijackv2" + QByteArray::fromHex("51") + "audioRoutingScore"
            + QByteArray::fromHex("312D015F") + "audioRoutingSetOwnershipToFalse" + QByteArray::fromHex("014B")
            + "remotescore" + QByteArray::fromHex("A5");
        writePacketToSocket(smartRouting(target, hijack, 106), "Smart routing hijack written: ");
    }

    void setOwnsConnection(bool owns)
    {""")
sub("main.cpp",
    """            else if (msg == "own:1" || msg == "own:0") {""",
    """            else if (msg == "takeover") {
                trayApp->takeOverAudio();
            }
            else if (msg == "own:1" || msg == "own:0") {""")
sub("main.cpp",
    """            m_audioOwner = zero ? QString() : parts.join(":");""",
    """            m_audioOwner = zero ? QString() : parts.join(":");
            if (!zero && m_audioOwner.compare(QBluetoothLocalDevice().address().toString(), Qt::CaseInsensitive) != 0)
                m_remoteOwner = m_audioOwner;""")
sub("main.cpp",
    """        else if (data.size() >= 12 && data.startsWith(QByteArray::fromHex("040004000e00")))""",
    """        else if (data.size() >= 12 && data.startsWith(QByteArray::fromHex("040004001100")))
        {
            QStringList mac;
            for (int i = 11; i >= 6; --i) mac << QString("%1").arg(static_cast<quint8>(data[i]), 2, 16, QChar('0')).toUpper();
            const QString sender = mac.join(":");
            const bool release = data.contains("SetOwnershipToFalse");
            LOG_INFO("Smart routing from " << sender << (release ? " (wants the audio: releasing)" : ""));
            if (release) {
                m_remoteOwner = sender;
                setOwnsConnection(false);
                if (mediaController) {
                    if (mediaController->getCurrentMediaState() == MediaController::MediaState::Playing) mediaController->pause();
                    mediaController->removeAudioOutputDevice();
                }
            }
        }
        else if (data.size() >= 12 && data.startsWith(QByteArray::fromHex("040004000e00")))""")
sub("main.cpp",
    """    QString m_bleSig;""",
    """    QString m_bleSig;
    QString m_remoteOwner;""")
print("librepods-local patches applied")
