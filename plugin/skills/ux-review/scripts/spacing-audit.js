// Runs in the page (Playwright `page.evaluate`, MCP `browser_evaluate`); rules in SKILL.md § Checklist, row V7.
// An empty array is the pass.
;(rootSelector) => {
    const root = document.querySelector(rootSelector || "body")
    const rect = (e) => e.getBoundingClientRect()
    const boxed = (e) => {
        const s = getComputedStyle(e)
        const border = parseFloat(s.borderLeftWidth) > 0 && parseFloat(s.borderTopWidth) > 0
        const fill = s.backgroundColor !== "rgba(0, 0, 0, 0)" && s.backgroundColor !== "transparent"
        const r = rect(e)
        return (border || fill) && r.width > 0 && r.height > 0
    }
    const contentRect = (e) => {
        let l = Infinity, r = -Infinity, t = Infinity, b = -Infinity
        const grow = (q) => {
            l = Math.min(l, q.left); r = Math.max(r, q.right); t = Math.min(t, q.top); b = Math.max(b, q.bottom)
        }
        const walker = document.createTreeWalker(e, NodeFilter.SHOW_TEXT)
        for (let n = walker.nextNode(); n; n = walker.nextNode()) {
            if (!n.textContent.trim()) continue
            const range = document.createRange()
            range.selectNodeContents(n)
            for (const q of range.getClientRects()) grow(q)
        }
        for (const s of e.querySelectorAll("svg")) grow(rect(s))
        return l === Infinity ? null : {l, r, t, b}
    }
    const label = (e) => (e.innerText || e.getAttribute("aria-label") || e.tagName).trim().replace(/\s+/g, " ").slice(0, 40)
    const out = []
    const all = [...root.querySelectorAll("*")].filter(boxed)

    for (const e of all) {
        const r = rect(e), s = getComputedStyle(e), c = contentRect(e)
        // Under 18px tall is a text highlight (selection, focused segment), not a box text sits in.
        const layout = e.querySelector("input, button, [role=group]") || [...e.querySelectorAll("*")].some(boxed)
        // An inline width is data geometry (a timeline bar, a progress fill): its slack is the value, not padding.
        if (!c || layout || e.style.width || r.width > 600 || r.height < 18) continue
        // A round or square badge centres one glyph; its side padding is the glyph's leftover.
        const badge = r.width <= r.height * 1.25
        const L = c.l - r.left - parseFloat(s.borderLeftWidth), R = r.right - parseFloat(s.borderRightWidth) - c.r
        const T = c.t - r.top - parseFloat(s.borderTopWidth), B = r.bottom - parseFloat(s.borderBottomWidth) - c.b
        const m = {L: Math.round(L), R: Math.round(R), T: Math.round(T), B: Math.round(B), h: Math.round(r.height)}
        if (Math.abs(L - R) > 2 || Math.abs(T - B) > 2) out.push({rule: "pad", el: label(e), ...m})
        if (!badge && Math.min(L, R) < 6) out.push({rule: "tight", el: label(e), ...m})
        const pill = !badge && parseFloat(s.borderTopLeftRadius) >= r.height / 2
        if (pill && Math.min(L, R) < r.height / 2 - 1) out.push({rule: "pill", el: label(e), ...m})
    }

    for (const e of all.filter((x) => rect(x).height >= 18)) {
        let box = e.parentElement
        while (box && box !== root && !boxed(box)) box = box.parentElement
        if (!box || box === root) continue
        const control = (d) => boxed(d) || d.matches("button, input, select, a, [role=tab], [role=group]")
        const starts = [...box.querySelectorAll("*")].filter(control).map((d) => rect(d).left)
        const text = contentRect(box)
        const inset = Math.min(...[...starts, text ? text.l : Infinity].map((x) => x - rect(box).left).filter((x) => x > 0))
        const gap = rect(box).right - rect(e).right
        if (gap > 0 && Number.isFinite(inset) && gap < inset - 4) {
            out.push({rule: "edge", el: label(e), gap: Math.round(gap), inset: Math.round(inset)})
        }
    }

    const siblings = new Map()
    for (const e of root.querySelectorAll("button, input, select, [role=combobox], [role=group]")) {
        // A group taller than a control is a layout row (a list item, a fieldset), not one control.
        if (rect(e).height < 24 || rect(e).height > 48 || !e.parentElement) continue
        if (!siblings.has(e.parentElement)) siblings.set(e.parentElement, [])
        siblings.get(e.parentElement).push(e)
    }
    for (const row of siblings.values()) {
        const heights = [...new Set(row.map((e) => Math.round(rect(e).height)))]
        if (heights.length > 1) out.push({rule: "height", el: row.map(label).join(" | "), heights})
    }
    return out
}
