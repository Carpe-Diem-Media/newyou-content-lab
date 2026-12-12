import { resolveDrop, indicatorBox } from "../vendor/pb_drop"

// The content model is flat. Geometry supplies the anchor; the server resolves its index.
export default {
  mounted() {
    this.dragged = null
    this.marker = document.createElement("div")
    this.marker.className = "builder-drop-marker"
    this.marker.setAttribute("aria-hidden", "true")
    document.body.appendChild(this.marker)
    this.start = event => {
      const node = event.target.closest("[data-node-id]")
      if (!node || this.el.dataset.editable !== "true") return
      this.dragged = node.dataset.nodeId
      event.dataTransfer.effectAllowed = "move"
      event.dataTransfer.setData("text/plain", this.dragged)
    }
    this.over = event => {
      if (!this.dragged) return
      event.preventDefault()
      event.dataTransfer.dropEffect = "move"
      const node = event.target.closest("[data-node-id]")
      const siblings = () => Array.from(this.el.querySelectorAll(":scope > [data-node-id]"))
      const target = resolveDrop({ x: event.clientX, y: event.clientY }, node, {
        rectOf: el => el.getBoundingClientRect(),
        styleOf: el => getComputedStyle(el || this.el),
        parentOf: () => null,
        childrenOf: siblings,
        idOf: el => el.dataset.nodeId,
        labelOf: el => el.dataset.nodeId,
        accepts: () => true,
        nests: () => false
      })
      this.target = target
      const box = indicatorBox(target, 0)
      if (box) {
        Object.assign(this.marker.style, { display: "block", left: `${box.left}px`, top: `${box.top}px`, width: `${box.width}px`, height: `${box.height}px` })
      } else this.marker.style.display = "none"
    }
    this.drop = event => {
      if (!this.dragged) return
      event.preventDefault()
      if (this.target?.anchor_id) this.pushEvent("drop", { id: this.dragged, anchor: this.target.anchor_id, before: this.target.anchor_before })
      this.clear()
    }
    this.clear = () => { this.dragged = null; this.target = null; this.marker.style.display = "none" }
    this.el.addEventListener("dragstart", this.start)
    this.el.addEventListener("dragover", this.over)
    this.el.addEventListener("drop", this.drop)
    this.el.addEventListener("dragend", this.clear)
  },
  destroyed() {
    this.el.removeEventListener("dragstart", this.start)
    this.el.removeEventListener("dragover", this.over)
    this.el.removeEventListener("drop", this.drop)
    this.el.removeEventListener("dragend", this.clear)
    this.marker.remove()
  }
}

// Only presentation changes with viewport width. LiveView owns the drafts.
export const Editor = {
  mounted() {
    this.small = matchMedia("(max-width: 600px)")
    this.resize = () => this.pushEvent("viewport", {mobile: this.small.matches})
    this.small.addEventListener("change", this.resize)
    if (this.small.matches) this.resize()
    this.handleEvent("editor-tool", ({id}) => {
      if (!this.small.matches) return
      this.el.querySelector("dialog[open]")?.close()
      this.el.querySelector("dialog#" + id)?.showModal()
    })
  },
  destroyed() { this.small.removeEventListener("change", this.resize) }
}
