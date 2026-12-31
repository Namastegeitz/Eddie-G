class_name SandboxSheet
extends RefCounted
## The test purchase sheet shown by the sandbox billing backend (beta link,
## desktop, test APK): makes it obvious no real money moves, and lets testers
## decline to test failures. Real store builds never show it: Google Play or
## the App Store shows its own payment sheet, in the player's currency.


static func make(product: Dictionary) -> PromptCard:
	var title := "Test purchase - no real money"
	var text := "%s\n%s\n\nThis build has no real payments, so nothing is charged and no card is asked for. In the Google Play and App Store versions, the store's own payment sheet appears here, priced in your currency (about %s)." % [
		String(product.get("title", product.id)), String(product.get("desc", "")), Store.price_label(product)]
	var card := PromptCard.make(title, text, [
		{"id": "buy", "text": "Buy (test, free)  %s" % Store.price_label(product), "color": UI.ACCENT},
		{"id": "cancel", "text": "Cancel"}], null, UI.BLUE)
	card.closed.connect(func(choice): Store.confirm_sandbox(String(product.id), choice == "buy"))
	return card
