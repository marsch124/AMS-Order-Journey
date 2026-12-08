import UIKit

/// Share from a shop's web page → Order Journey (0.2, pick 6). Lane `intake` fills this in.
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        extensionContext?.completeRequest(returningItems: nil)
    }
}
