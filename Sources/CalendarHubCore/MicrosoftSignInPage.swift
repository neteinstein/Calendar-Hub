import Foundation

/// What a read of Outlook on the web finds when Microsoft's sign-in page doesn't send it back to
/// Outlook by itself, from what `factsScript` reports: how many accounts the page offers to pick,
/// and whether it asks for a password or whether to stay signed in. Only counts and yes/no
/// leave the page, never anything that names the account.
///
/// When Outlook's own sign-in runs out, Outlook sends the page through Microsoft's sign-in. That
/// usually sends it straight back, but Microsoft can stop on "Pick an account" instead, with the
/// one account that is signed in, though one click on it is all it takes. A read makes that click
/// itself (see `picksAccountItself`), so the sync doesn't wait for someone to open the window.
public struct MicrosoftSignInPage: Equatable, Sendable {
    /// Accounts the page offers to pick, not counting "Use another account".
    public var accounts: Int
    public var asksForPassword: Bool
    public var asksToStaySignedIn: Bool

    public init(accounts: Int = 0, asksForPassword: Bool = false, asksToStaySignedIn: Bool = false) {
        self.accounts = accounts
        self.asksForPassword = asksForPassword
        self.asksToStaySignedIn = asksToStaySignedIn
    }

    /// From `factsScript`'s answer. Nil when it isn't one (the page was still loading, say).
    public init?(facts: Any?) {
        guard let facts = facts as? [String: Any], let accounts = facts["accounts"] as? NSNumber else { return nil }
        self.init(
            accounts: accounts.intValue,
            asksForPassword: (facts["password"] as? NSNumber)?.boolValue ?? false,
            asksToStaySignedIn: (facts["staySignedIn"] as? NSNumber)?.boolValue ?? false)
    }

    /// Whether a read picks the account itself: the page offers exactly one, and asks for
    /// nothing else. That is the click the user would make, on the account already signed in to
    /// this window. With more accounts the choice is the user's, and a password, a code or
    /// "Stay signed in?" is never answered for them.
    public var picksAccountItself: Bool {
        accounts == 1 && !asksForPassword && !asksToStaySignedIn
    }

    /// What the page asks, for the log.
    public var summary: String {
        if asksForPassword { return "asks for a password" }
        if asksToStaySignedIn { return "asks whether to stay signed in" }
        if accounts == 1 { return "asks to pick the one account it offers" }
        if accounts > 1 { return "asks to pick one of \(accounts) accounts" }
        return "asks for something else (a code, a security key, or shows an error)"
    }

    /// Finds the account tiles of Microsoft's "Pick an account": the buttons in its tile list
    /// whose test id is an account's sign-in name, which leaves out "Use another account"
    /// (`otherTile`) and each tile's own menu. Only visible ones count.
    private static let tilesFunction = #"""
    const visible = e => !!e && e.getClientRects().length > 0;
    const accountTiles = () => [...new Set(document.querySelectorAll(
        '#tilesHolder [role=button][data-test-id], .tile-container [role=button][data-test-id]'))]
      .filter(e => e.id !== 'otherTile' && (e.getAttribute('data-test-id') || '').includes('@') && visible(e));
    """#

    /// Answers `{ accounts, password, staySignedIn }` for `init(facts:)`.
    public static let factsScript = """
    (() => {
      \(tilesFunction)
      return {
        accounts: accountTiles().length,
        password: [...document.querySelectorAll('input[type=password]')].some(visible),
        staySignedIn: visible(document.getElementById('KmsiCheckboxField')) || visible(document.getElementById('kmsiTitle')),
      };
    })()
    """

    /// Clicks the one account on "Pick an account". Answers whether it did: not when the page
    /// no longer offers exactly one.
    public static let pickScript = """
    (() => {
      \(tilesFunction)
      const tiles = accountTiles();
      if (tiles.length !== 1) return false;
      tiles[0].click();
      return true;
    })()
    """
}
