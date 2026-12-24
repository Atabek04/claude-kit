// Runs in the page (Playwright `page.evaluate`, MCP `browser_evaluate`); rules in SKILL.md § Checklist, row V6.
// Call it before and after a state change: the second call also returns the boxes that changed size.
;(rootSelector) => {
    const root = document.querySelector(rootSelector || "body")
    const px = parseFloat
    const box = (e) => e.getBoundingClientRect()
    const name = (e) => (e.getAttribute("aria-label") || e.innerText || e.id || e.tagName).trim().replace(/\s+/g, " ").slice(0, 40)
    const visible = (e) => e.checkVisibility({visibilityProperty: true, opacityProperty: true}) && box(e).width > 1
    const textWidth = (e, text) => {
        const c = document.createElement("canvas").getContext("2d")
        c.font = getComputedStyle(e).font
        return c.measureText(text)
    }
    const typed = (e) => e.matches("textarea, input:not([type=checkbox], [type=radio], [type=range], [type=color], [type=file], [type=hidden], [type=submit], [type=button])")
    const out = []
    const all = [...root.querySelectorAll("*")].filter(visible)

    // The top edge of the rule drawn along the bottom of an element: a border or an inset shadow.
    const ruleTop = (e) => {
        const s = getComputedStyle(e)
        const inset = [...s.boxShadow.matchAll(/(-?[\d.]+)px (-?[\d.]+)px ([\d.]+)px (-?[\d.]+)px inset/g)]
            .filter((m) => px(m[1]) === 0 && px(m[2]) < 0 && px(m[3]) === 0).map((m) => -px(m[2]))
        const border = s.borderBottomStyle === "none" ? 0 : px(s.borderBottomWidth)
        const thick = Math.max(border, ...inset, 0)
        return thick ? box(e).bottom - thick : null
    }
    for (const e of all.filter((x) => x.matches("input") && typed(x))) {
        const s = getComputedStyle(e), r = box(e), m = textWidth(e, "x")
        const top = r.top + px(s.borderTopWidth) + px(s.paddingTop)
        const bottom = r.bottom - px(s.borderBottomWidth) - px(s.paddingBottom)
        const caretBottom = (top + bottom + m.fontBoundingBoxAscent + m.fontBoundingBoxDescent) / 2
        for (let p = e, hops = 0; p && hops < 4; p = p.parentElement, hops++) {
            const rule = ruleTop(p)
            if (rule === null) continue
            const clear = Math.round(rule - caretBottom)
            if (clear < 3) out.push({rule: "caret", el: name(e), clear})
            break
        }
    }

    for (const e of all.filter(typed)) {
        const w = box(e).width
        if (!e.value || e.matches("textarea, [type=search], [role=combobox]") || w < 640) continue
        const empty = 1 - textWidth(e, e.value).width / w
        if (empty > 0.7) out.push({rule: "wide", el: name(e), width: Math.round(w), empty: +empty.toFixed(2)})
    }

    const drawn = (e) => {
        const s = getComputedStyle(e)
        return px(s.borderTopWidth) > 0 || s.boxShadow !== "none" || s.backgroundColor !== "rgba(0, 0, 0, 0)"
    }
    const now = all.filter((e) => box(e).width >= 200 && box(e).height >= 80 && drawn(e))
        .map((e) => ({el: name(e), x: box(e).left, y: box(e).top, w: box(e).width, h: box(e).height}))
    const near = (a, b) => Math.abs(a - b) <= 4
    for (const was of window.__lookAudit || []) {
        const same = now.filter((b) => near(b.x, was.x) && near(b.w, was.w) && b.y < was.y + was.h && was.y < b.y + b.h)
        if (!same.length || same.some((b) => near(b.h, was.h))) continue
        const closest = same.sort((a, b) => Math.abs(a.h - was.h) - Math.abs(b.h - was.h))[0]
        out.push({rule: "resize", el: closest.el, before: Math.round(was.h), after: Math.round(closest.h)})
    }
    window.__lookAudit = now
    return out
}
