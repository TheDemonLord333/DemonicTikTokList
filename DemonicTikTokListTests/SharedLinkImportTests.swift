//
//  SharedLinkImportTests.swift
//  DemonicTikTokListTests
//

import Foundation
import SwiftData
import Testing
@testable import DemonicTikTokList

struct SharedLinkImportTests {

    @Test func readsSharedTextFromAppURL() throws {
        let url = try #require(URL(string: "demonictiktoklist://add?link=https%3A%2F%2Fwww.tiktok.com%2F%40demonlord%3F_t%3Dabc%26_r%3D1"))
        #expect(SharedLinkImport.sharedText(from: url) == "https://www.tiktok.com/@demonlord?_t=abc&_r=1")
    }

    @Test(arguments: [
        "https://www.tiktok.com/@demonlord",
        "demonictiktoklist://open?link=abc",
        "demonictiktoklist://add",
        "demonictiktoklist://add?link=%20%20",
        "otherapp://add?link=https%3A%2F%2Fwww.tiktok.com%2F%40demonlord"
    ])
    func ignoresOtherURLs(string: String) throws {
        let url = try #require(URL(string: string))
        #expect(SharedLinkImport.sharedText(from: url) == nil)
    }

    @Test func extractsPlainProfileLink() {
        #expect(SharedLinkImport.extractLink(from: " https://www.tiktok.com/@demonlord?_t=8abc&_r=1 ")
            == "https://www.tiktok.com/@demonlord?_t=8abc&_r=1")
    }

    @Test func extractsLinkFromShareText() throws {
        let text = "Schau dir das Profil von Demon Lord auf TikTok an! https://www.tiktok.com/@demonlord?_t=ZN-8abc&_r=1"
        let link = try #require(SharedLinkImport.extractLink(from: text))
        #expect(try TikTokURLParser.parse(link) == .profile(username: "demonlord"))
    }

    @Test func prefersTikTokLinkOverOtherLinks() throws {
        let text = "Mehr auf https://example.org und hier: https://vm.tiktok.com/ZMabc123/"
        let link = try #require(SharedLinkImport.extractLink(from: text))
        #expect(try TikTokURLParser.parse(link) == .shortLink(URL(string: "https://vm.tiktok.com/ZMabc123/")!))
    }

    @Test func returnsFirstLinkWhenNoneIsValidSoErrorsStaySpecific() {
        #expect(SharedLinkImport.extractLink(from: "Video: https://www.tiktok.com/@demonlord/video/123")
            == "https://www.tiktok.com/@demonlord/video/123")
    }

    @Test func returnsNilWithoutLink() {
        #expect(SharedLinkImport.extractLink(from: "Kein Link hier") == nil)
        #expect(SharedLinkImport.extractLink(from: "   ") == nil)
    }
}

@MainActor
@Suite(.serialized)
struct SharedProfileImportControllerTests {
    let container: ModelContainer
    let controller: ProfileListController

    init() throws {
        container = try ModelContainer(
            for: TikTokProfile.self,
            configurations: ModelConfiguration(UUID().uuidString, isStoredInMemoryOnly: true)
        )
        controller = ProfileListController(
            modelContext: container.mainContext,
            service: MockProfileService(),
            imageStore: ProfileImageStore(
                directory: FileManager.default.temporaryDirectory
                    .appendingPathComponent("ImportTests-\(UUID().uuidString)", isDirectory: true)
            ),
            refreshesAutomatically: false
        )
    }

    @Test func importsSharedProfile() async throws {
        let profile = try await controller.importSharedText("Schau mal: https://www.tiktok.com/@DemonLord?_t=abc&_r=1")
        #expect(profile.username == "demonlord")
        #expect(profile.profileURLString == "https://www.tiktok.com/@demonlord")
        #expect(controller.allProfiles().count == 1)
    }

    @Test func reportsAlreadySavedProfileWithUsername() async throws {
        try await controller.importSharedText("https://www.tiktok.com/@demonlord")
        await #expect(throws: ProfileImportError.alreadyInList(username: "demonlord")) {
            try await controller.importSharedText("https://tiktok.com/@DemonLord?is_from_webapp=1")
        }
        #expect(controller.allProfiles().count == 1)
    }

    @Test func rejectsSharedVideoAndTextWithoutLink() async {
        await #expect(throws: TikTokLinkError.videoLink) {
            try await controller.importSharedText("https://www.tiktok.com/@demonlord/video/123")
        }
        await #expect(throws: ProfileImportError.noLinkFound) {
            try await controller.importSharedText("Nur Text")
        }
        #expect(controller.allProfiles().isEmpty)
    }
}
