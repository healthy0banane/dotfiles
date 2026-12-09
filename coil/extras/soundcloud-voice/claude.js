// Coil voice control opens the Claude app as https://claude.ai/…#coil-msg=<url-encoded text>.
// Only then: remove the marker and type the text into the message box. It never sends:
// you read it and press Enter. Works on chats, projects and Claude Code projects.
(() => {
  const m = location.hash.match(/^#coil-msg=(.*)$/s);
  if (!m) return;
  let text;
  try { text = decodeURIComponent(m[1]); } catch (e) { return; }
  history.replaceState(null, "", location.pathname + location.search);
  if (!text.trim()) return;

  const visible = (el) => {
    const r = el.getBoundingClientRect();
    return r.width > 0 && r.height > 0 && getComputedStyle(el).visibility !== "hidden";
  };
  // the message box: the lowest visible editable field on the page
  const findBox = () => {
    const boxes = [...document.querySelectorAll('div[contenteditable="true"], textarea')].filter(visible);
    boxes.sort((a, b) => b.getBoundingClientRect().bottom - a.getBoundingClientRect().bottom);
    return boxes[0] || null;
  };
  const fill = (box) => {
    box.focus();
    if (box.tagName === "TEXTAREA") {
      const set = Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype, "value").set;
      set.call(box, text);
      box.dispatchEvent(new Event("input", { bubbles: true }));
    } else {
      document.execCommand("selectAll", false);
      document.execCommand("insertText", false, text);
    }
    const typed = box.tagName === "TEXTAREA" ? box.value : box.innerText;
    return typed.trim().length > 0;
  };

  const started = Date.now();
  const tryFill = () => {
    const box = findBox();
    if (box && fill(box)) return;
    if (Date.now() - started < 20000) setTimeout(tryFill, 400);
  };
  tryFill();
})();
