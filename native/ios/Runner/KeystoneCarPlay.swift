import CarPlay
import UIKit

/// CarPlay (audio app). Shows Songs, Playlists and Now Playing. Everything it plays goes through the same
/// command path as Siri (AuroraSiri.send), so the Flutter side needs nothing extra.
/// Needs the Apple-granted entitlement com.apple.developer.carplay-audio; without it the app simply does not appear in CarPlay.
@objc(KeystoneCarPlaySceneDelegate)
final class KeystoneCarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
  private var controller: CPInterfaceController?

  func templateApplicationScene(_ scene: CPTemplateApplicationScene,
                                didConnect interfaceController: CPInterfaceController) {
    controller = interfaceController
    interfaceController.setRootTemplate(makeRoot(), animated: false, completion: nil)
  }

  func templateApplicationScene(_ scene: CPTemplateApplicationScene,
                                didDisconnectInterfaceController interfaceController: CPInterfaceController) {
    controller = nil
  }

  private func item(_ title: String, _ detail: String?, symbol: String? = nil,
                    action: @escaping () -> Void) -> CPListItem {
    let it = CPListItem(text: title, detailText: detail)
    if let symbol, let img = UIImage(systemName: symbol) { it.setImage(img) }
    it.handler = { [weak self] _, done in
      action()
      self?.controller?.pushTemplate(CPNowPlayingTemplate.shared, animated: true, completion: nil)
      done()
    }
    return it
  }

  private func makeRoot() -> CPTemplate {
    let catalog = AuroraCatalog.load()
    let limit = max(10, CPListTemplate.maximumItemCount)

    var songItems: [CPListItem] = [
      item("Shuffle liked songs", nil, symbol: "shuffle") { AuroraSiri.send("shuffle") },
      item("Liked songs", nil, symbol: "heart.fill") { AuroraSiri.send("liked") },
    ]
    for row in catalog.songs.prefix(limit - songItems.count) where row.count >= 3 {
      let id = row[0], title = row[1], artist = row[2]
      songItems.append(item(title, artist.isEmpty ? nil : artist) { AuroraSiri.send("track", id, title: title) })
    }
    let songs = CPListTemplate(title: "Songs", sections: [CPListSection(items: songItems)])
    songs.tabTitle = "Songs"
    songs.tabImage = UIImage(systemName: "music.note")

    var listItems: [CPListItem] = []
    for name in catalog.playlists.prefix(limit) {
      listItems.append(item(name, nil, symbol: "music.note.list") { AuroraSiri.send("playlist", name) })
    }
    if listItems.isEmpty {
      listItems.append(CPListItem(text: "No playlists yet", detailText: "Create one in Keystone on your iPhone"))
    }
    let lists = CPListTemplate(title: "Playlists", sections: [CPListSection(items: listItems)])
    lists.tabTitle = "Playlists"
    lists.tabImage = UIImage(systemName: "music.note.list")

    let now = CPNowPlayingTemplate.shared
    now.tabTitle = "Now Playing"
    now.tabImage = UIImage(systemName: "play.circle")

    return CPTabBarTemplate(templates: [songs, lists, now])
  }
}
