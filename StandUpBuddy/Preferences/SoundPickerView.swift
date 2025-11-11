//
//  SoundPickerView.swift
//  StandUpBuddy
//
//  Created on November 8, 2025.
//

import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct SoundPickerView: View {
    let label: String
    @Binding var selectedSound: String
    let soundService: SoundService

    @State private var availableSounds: [String] = []

    var body: some View {
        HStack {
            Text(label)
                .frame(width: 120, alignment: .trailing)

            Picker("", selection: $selectedSound) {
                ForEach(availableSounds, id: \.self) { sound in
                    Text(sound).tag(sound)
                }
            }
            .frame(width: 150)

            Button("Preview") {
                soundService.preview(soundName: selectedSound)
            }
            .buttonStyle(.bordered)

            Button("Browse...") {
                browseSoundFile()
            }
            .buttonStyle(.bordered)
        }
        .onAppear {
            refreshSounds()
        }
    }

    private func refreshSounds() {
        availableSounds = soundService.availableSounds()
        // Ensure selected sound is valid
        if !availableSounds.contains(selectedSound), let first = availableSounds.first {
            selectedSound = first
        }
    }

    private func browseSoundFile() {
        let openPanel = NSOpenPanel()
        openPanel.title = "Choose a Sound File"
        openPanel.message = "Select an audio file (.aiff, .wav, .mp3, .caf)"
        openPanel.allowedContentTypes = [
            .audio,
            .mp3,
            .wav,
            .aiff
        ]
        openPanel.allowsMultipleSelection = false
        openPanel.canChooseDirectories = false
        openPanel.canChooseFiles = true

        openPanel.begin { response in
            guard response == .OK, let url = openPanel.url else { return }

            // Get the custom sounds directory
            let supportDir = FileManager.default.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            ).first!
            let appDir = supportDir.appendingPathComponent("StandUpBuddy", isDirectory: true)
            let soundsDir = appDir.appendingPathComponent("Sounds", isDirectory: true)

            // Create directory if needed
            try? FileManager.default.createDirectory(
                at: soundsDir,
                withIntermediateDirectories: true,
                attributes: nil
            )

            // Copy the file
            let fileName = url.lastPathComponent
            let destination = soundsDir.appendingPathComponent(fileName)

            // Remove existing file if present
            try? FileManager.default.removeItem(at: destination)

            do {
                try FileManager.default.copyItem(at: url, to: destination)

                // Refresh the sounds list and select the new sound
                refreshSounds()
                selectedSound = url.deletingPathExtension().lastPathComponent
            } catch {
                print("Failed to copy sound file: \(error.localizedDescription)")
            }
        }
    }
}

#Preview {
    SoundPickerView(
        label: "Test sound:",
        selectedSound: .constant("Chime"),
        soundService: SoundService()
    )
}
