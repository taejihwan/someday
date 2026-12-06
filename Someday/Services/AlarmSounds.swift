import Foundation
import AVFoundation
import Observation

/// 알람 소리 하나
struct AlarmSound: Identifiable, Hashable {
    /// "builtin:alarm-chime", "custom:<uuid>", "system"
    let id: String
    let name: String
    /// 알림·AlarmKit에 넘기는 파일 이름 (앱 번들 또는 Library/Sounds 안). 아이폰 기본음이면 nil
    let fileName: String?
    var isCustom: Bool { id.hasPrefix("custom:") }
}

/// 알람 소리 목록과 가져오기
///
/// - 기본 소리: `Someday/Sounds/*.wav` (scripts/make-alarm-sounds.py로 합성, 앱 번들에 들어감)
/// - 내 소리: 파일 앱에서 고른 음악을 CAF로 바꿔 `Library/Sounds/custom-<uuid>.caf`에 저장.
///   iOS는 알림·알람 소리를 앱 번들이나 이 폴더에서만 찾고, 30초까지만 울리므로 앞 29초로 자른다.
/// - 내 소리 이름은 UserDefaults에 둔다 (파일과 함께 이 기기에만 있음, 백업 JSON에는 들어가지 않음)
enum AlarmSoundLibrary {
    static let systemID = "system"
    static let defaultID = "builtin:alarm-chime"
    static let maxSeconds = 29.0

    static let builtin: [AlarmSound] = [
        AlarmSound(id: "builtin:alarm-chime", name: "차임", fileName: "alarm-chime.wav"),
        AlarmSound(id: "builtin:alarm-marimba", name: "마림바", fileName: "alarm-marimba.wav"),
        AlarmSound(id: "builtin:alarm-digital", name: "디지털", fileName: "alarm-digital.wav"),
        AlarmSound(id: "builtin:alarm-sunrise", name: "새벽", fileName: "alarm-sunrise.wav"),
    ]
    static let system = AlarmSound(id: systemID, name: "아이폰 기본음", fileName: nil)

    private static let namesKey = "customAlarmSoundNames"

    /// Library/Sounds (없으면 만든다)
    static var soundsDirectory: URL {
        let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
        let url = library.appendingPathComponent("Sounds", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private static var customNames: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: namesKey) as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: namesKey) }
    }

    /// 가져온 내 소리 (이름 순)
    static func customSounds() -> [AlarmSound] {
        let names = customNames
        let files = (try? FileManager.default.contentsOfDirectory(atPath: soundsDirectory.path)) ?? []
        return files
            .filter { $0.hasPrefix("custom-") && $0.hasSuffix(".caf") }
            .map { file in
                let key = String(file.dropFirst("custom-".count).dropLast(".caf".count))
                return AlarmSound(id: "custom:\(key)", name: names[key] ?? "내 소리", fileName: file)
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func all() -> [AlarmSound] { builtin + [system] + customSounds() }

    /// id로 찾기. 지워진 내 소리면 기본 소리로
    static func sound(id: String) -> AlarmSound {
        all().first { $0.id == id } ?? builtin[0]
    }

    /// 미리 듣기용 파일 위치
    static func url(for sound: AlarmSound) -> URL? {
        guard let fileName = sound.fileName else { return nil }
        if sound.isCustom { return soundsDirectory.appendingPathComponent(fileName) }
        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        return Bundle.main.url(forResource: base, withExtension: ext)
    }

    enum ImportError: LocalizedError {
        case unreadable
        var errorDescription: String? {
            "이 파일은 읽을 수 없어요. Apple Music처럼 보호된 곡은 쓸 수 없고, 파일 앱에 있는 mp3·m4a·wav 파일을 골라 주세요."
        }
    }

    /// 파일 앱에서 고른 음악을 알람 소리로 가져온다 (앞 29초, CAF로 변환)
    @discardableResult
    static func importSound(from source: URL) throws -> AlarmSound {
        let accessing = source.startAccessingSecurityScopedResource()
        defer { if accessing { source.stopAccessingSecurityScopedResource() } }

        let key = UUID().uuidString
        let fileName = "custom-\(key).caf"
        let destination = soundsDirectory.appendingPathComponent(fileName)
        do {
            try convert(source, to: destination, maxSeconds: maxSeconds)
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw ImportError.unreadable
        }
        let name = source.deletingPathExtension().lastPathComponent
        customNames[key] = name
        return AlarmSound(id: "custom:\(key)", name: name, fileName: fileName)
    }

    static func delete(_ sound: AlarmSound) {
        guard sound.isCustom, let fileName = sound.fileName else { return }
        try? FileManager.default.removeItem(at: soundsDirectory.appendingPathComponent(fileName))
        customNames.removeValue(forKey: String(sound.id.dropFirst("custom:".count)))
    }

    /// 어떤 오디오든 16비트 PCM CAF로 (알림 소리가 지원하는 형식), 앞 maxSeconds초만
    static func convert(_ source: URL, to destination: URL, maxSeconds: Double) throws {
        let input = try AVAudioFile(forReading: source)
        let format = input.processingFormat
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: format.sampleRate,
            AVNumberOfChannelsKey: format.channelCount,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        let output = try AVAudioFile(forWriting: destination, settings: settings,
                                     commonFormat: format.commonFormat, interleaved: format.isInterleaved)
        var remaining = min(input.length, AVAudioFramePosition(maxSeconds * format.sampleRate))
        while remaining > 0 {
            let chunk = AVAudioFrameCount(min(remaining, 8192))
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunk) else { break }
            try input.read(into: buffer, frameCount: chunk)
            if buffer.frameLength == 0 { break }
            try output.write(from: buffer)
            remaining -= AVAudioFramePosition(buffer.frameLength)
        }
    }
}

/// 소리 미리 듣기 (한 번에 하나)
@Observable
final class AlarmSoundPreview {
    private var player: AVAudioPlayer?
    private(set) var playingID: String?

    func toggle(_ sound: AlarmSound) {
        if playingID == sound.id { stop(); return }
        stop()
        guard let url = AlarmSoundLibrary.url(for: sound) else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        player = try? AVAudioPlayer(contentsOf: url)
        player?.play()
        playingID = player == nil ? nil : sound.id
        // 다 들으면 재생 표시를 끈다
        if let duration = player?.duration {
            let id = sound.id
            DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.1) { [weak self] in
                if self?.playingID == id { self?.stop() }
            }
        }
    }

    func stop() {
        player?.stop()
        player = nil
        playingID = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
    }
}
