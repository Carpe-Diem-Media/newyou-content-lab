// Presentation preferences only. LiveView still decides which controls exist.
export default {
  mounted() {
    const root = this.el
    const drawer = root.querySelector("#mobile-nav")
    const trigger = root.querySelector("#menu-trigger")
    const collapse = root.querySelector("#collapse")
    const account = root.querySelector("#account")
    const narrow = matchMedia("(max-width: 60rem)")
    const controller = new AbortController()
    this.controller = controller
    const on = (node, event, fn) => node?.addEventListener(event, fn, {signal: controller.signal})
    this.sync = () => {
      root.classList.toggle("compact", this.compact)
      collapse?.setAttribute("aria-expanded", String(!this.compact))
      trigger?.setAttribute("aria-expanded", String(!!drawer?.open))
    }
    this.compact = localStorage.getItem("folio:compact") === "yes"
    this.sync()
    on(collapse,"click", () => {
      this.compact = !this.compact
      this.sync()
      localStorage.setItem("folio:compact", this.compact ? "yes" : "no")
    })
    on(trigger,"click", () => { drawer.showModal(); this.sync() })
    on(root.querySelector("#menu-close"),"click", () => drawer.close())
    on(drawer,"close", this.sync)
    on(drawer,"click", e => { if (e.clientX > drawer.offsetWidth) drawer.close() })
    on(narrow,"change", () => { if (!narrow.matches) drawer?.close() })
    on(document,"click", e => { if (!account.contains(e.target)) account.open = false })
    on(document,"keydown", e => {
      if (e.key === "Escape" && account.open) {
        account.open = false
        account.querySelector("summary").focus()
      }
      if (e.key === "/" && (e.ctrlKey || e.metaKey) && !e.altKey && !e.shiftKey &&
          !e.defaultPrevented && !e.isComposing && !account.open &&
          !root.querySelector("dialog[open], .focus-editor") &&
          !e.target.closest("input,textarea,select,[contenteditable]")) {
        const field = root.querySelector(".global-search input")
        if (field) { e.preventDefault(); field.focus() }
      }
    })
    on(window,"beforeunload", e => {
      if (root.querySelector('[data-dirty="true"]')) { e.preventDefault(); e.returnValue = true }
    })
    const current = root.querySelector("#content-tabs [aria-current]")
    if (current && current.offsetLeft + current.offsetWidth > current.parentElement.clientWidth) {
      current.parentElement.scrollLeft = Math.max(0, current.offsetLeft - 45)
    }
  },
  updated() { this.sync() },
  destroyed() { this.controller.abort() }
}
