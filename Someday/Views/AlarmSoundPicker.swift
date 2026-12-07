import SwiftUI
import UniformTypeIdentifiers

/// 알람 소리 고르기: 기본 소리, 아이폰 기본음, 내 소리(파일 앱에서 가져오기)
/// - 줄을 누르면 고르고, 재생 버튼으로 미리 듣기
/// - 내 소리는 왼쪽으로 밀어서 지우기
struct AlarmSoundPicker: View {
    @Binding var selection: String

    @State private var customSounds = AlarmSoundLibrary.customSounds()
    @State private var preview = AlarmSoundPreview()
    @State private var showImporter = false
    @State private var isImporting = false
    @State private var message: String?

    var body: some View {
        List {
            Section("기본 소리") {
                ForEach(AlarmSoundLibrary.builtin) { row($0) }
                row(AlarmSoundLibrary.system)
            }

            Section {
                ForEach(customSounds) { sound in
                    row(sound)
                        .swipeActions(edge: .trailing) {
                            Button("삭제", role: .destructive) { remove(sound) }
                        }
                }
                Button {
                    showImporter = true
                } label: {
                    if isImporting {
                        HStack {
                            ProgressView()
                            Text("가져오는 중…")
                        }
                    } else {
                        Label("파일에서 가져오기", systemImage: "plus.circle.fill")
                    }
                }
                .disabled(isImporting)
            } header: {
                Text("내 소리")
            } footer: {
                Text("파일 앱에 있는 mp3·m4a·wav 파일을 쓸 수 있어요. 아이폰은 알람 소리를 30초까지만 울려서 앞부분 29초만 가져와요. Apple Music 곡처럼 보호된 곡은 쓸 수 없어요. 내 소리는 이 기기에만 저장되고 백업 파일에는 들어가지 않아요.")
            }
        }
        .listStyle(.insetGrouped)
        .themedList()
        .navigationTitle("알람 소리")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { preview.stop() }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.audio]) { result in
            importFile(result)
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("확인", role: .cancel) {}
        }
    }

    private func row(_ sound: AlarmSound) -> some View {
        let isSelected = sound.id == selection
        let isPlaying = preview.playingID == sound.id
        return HStack(spacing: 12) {
            Button {
                selection = sound.id
            } label: {
                HStack {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelected ? Color.brand : Color.secondary)
                        .font(.title3)
                    Text(sound.name)
                        .foregroundStyle(Color.ink)
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])

            if sound.fileName != nil {
                Button {
                    preview.toggle(sound)
                } label: {
                    Image(systemName: isPlaying ? "stop.circle.fill" : "play.circle.fill")
                        .font(.title2)
                        .foregroundStyle(Color.brand)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(isPlaying ? "\(sound.name) 멈추기" : "\(sound.name) 미리 듣기")
            }
        }
        .frame(minHeight: 44)
    }

    private func importFile(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        isImporting = true
        // 변환은 잠깐 걸릴 수 있어서 화면을 멈추지 않게 뒤에서
        Task {
            let outcome = await Task.detached(priority: .userInitiated) {
                Result { try AlarmSoundLibrary.importSound(from: url) }
            }.value
            isImporting = false
            switch outcome {
            case .success(let sound):
                customSounds = AlarmSoundLibrary.customSounds()
                selection = sound.id
            case .failure(let error):
                message = error.localizedDescription
            }
        }
    }

    private func remove(_ sound: AlarmSound) {
        if preview.playingID == sound.id { preview.stop() }
        AlarmSoundLibrary.delete(sound)
        customSounds = AlarmSoundLibrary.customSounds()
        if selection == sound.id { selection = AlarmSoundLibrary.defaultID }
    }
}

#Preview {
    @Previewable @State var selection = AlarmSoundLibrary.defaultID
    NavigationStack {
        AlarmSoundPicker(selection: $selection)
    }
}
