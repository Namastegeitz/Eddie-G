class_name WebTextPrompt
extends RefCounted
## A real text box from the web page, for typing in the web version. A phone
## browser only brings up its keyboard for a box on the page itself, not for
## one drawn inside the game, so on the web the game asks the page for this
## small dialog (title, text box, Cancel and OK). Built with JavaScriptBridge
## objects, no eval, so it works in any page that holds the game.

static var _overlay = null
static var _keep: Array = []       # the page's callbacks into the game stay alive while the dialog is up


static func available() -> bool:
	return OS.has_feature("web")


static func is_open() -> bool:
	return _overlay != null


## Show the dialog; done(text) runs after OK or Enter, done("") after Cancel.
static func open(title: String, placeholder: String, ok_text: String, max_len: int, done: Callable) -> bool:
	if not available():
		return false
	close()
	var doc = JavaScriptBridge.get_interface("document")
	if doc == null:
		return false
	var ov = doc.createElement("div")
	ov.id = "canopy-text-prompt"
	ov.setAttribute("role", "dialog")
	ov.setAttribute("aria-modal", "true")
	ov.setAttribute("aria-label", title)
	ov.style.cssText = "position:fixed;left:0;top:0;right:0;bottom:0;z-index:2147483000;display:flex;align-items:center;justify-content:center;background:rgba(0,0,0,0.6);font-family:system-ui,-apple-system,'Segoe UI',Roboto,sans-serif;touch-action:manipulation"
	var box = doc.createElement("div")
	box.style.cssText = "width:min(86vw,440px);background:#163a26;border:3px solid #9cf06a;border-radius:18px;padding:20px;box-sizing:border-box;color:#eef6ea;box-shadow:0 10px 40px rgba(0,0,0,0.5)"
	var head = doc.createElement("div")
	head.textContent = title
	head.style.cssText = "font-size:22px;font-weight:700;margin:0 0 12px;color:#9cf06a"
	var input = doc.createElement("input")
	input.id = "canopy-text-prompt-input"
	input.type = "text"
	for kv in [["autocomplete", "off"], ["autocapitalize", "none"], ["autocorrect", "off"], ["spellcheck", "false"], ["enterkeyhint", "done"], ["aria-label", title]]:
		input.setAttribute(kv[0], kv[1])
	input.maxLength = max_len
	input.placeholder = placeholder
	# 22px text: phones don't zoom the page into a box with text this size
	input.style.cssText = "display:block;width:100%;box-sizing:border-box;font-size:22px;padding:12px 14px;border-radius:12px;border:2px solid #2f6a44;background:#0b2416;color:#ffffff;outline:none;letter-spacing:1px"
	var row = doc.createElement("div")
	row.style.cssText = "display:flex;gap:10px;margin-top:14px"
	var cancel = doc.createElement("button")
	cancel.type = "button"
	cancel.textContent = "Cancel"
	cancel.style.cssText = "flex:1;font-size:20px;font-weight:700;padding:13px;border-radius:12px;border:0;background:#2a4a36;color:#eef6ea"
	var ok = doc.createElement("button")
	ok.id = "canopy-text-prompt-ok"
	ok.type = "button"
	ok.textContent = ok_text
	ok.style.cssText = "flex:1;font-size:20px;font-weight:700;padding:13px;border-radius:12px;border:0;background:#9cf06a;color:#0c2618"
	var finish := func(text: String) -> void:
		close()
		done.call_deferred(text)
	var on_ok = JavaScriptBridge.create_callback(func(_args): finish.call(String(input.value)))
	var on_cancel = JavaScriptBridge.create_callback(func(_args): finish.call(""))
	var on_key = JavaScriptBridge.create_callback(func(args):
		var key := String(args[0].key)
		if key == "Enter":
			args[0].preventDefault()
			finish.call(String(input.value))
		elif key == "Escape":
			finish.call(""))
	ok.addEventListener("click", on_ok)
	cancel.addEventListener("click", on_cancel)
	input.addEventListener("keydown", on_key)
	_keep = [on_ok, on_cancel, on_key]
	row.appendChild(cancel)
	row.appendChild(ok)
	box.appendChild(head)
	box.appendChild(input)
	box.appendChild(row)
	ov.appendChild(box)
	doc.body.appendChild(ov)
	_overlay = ov
	input.focus()
	return true


static func close() -> void:
	if _overlay == null:
		return
	_overlay.remove()
	_overlay = null
	var doc = JavaScriptBridge.get_interface("document")
	var canvas = doc.querySelector("canvas") if doc != null else null
	if canvas != null:
		canvas.focus()       # keys go back to the game
