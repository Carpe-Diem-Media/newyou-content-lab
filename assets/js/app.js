import Shell from "./shell"
import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import Builder from "./builder"
const csrf = document.querySelector('meta[name="csrf-token"]').content
const live = new LiveSocket("/live", Socket, {params: {_csrf_token: csrf}, hooks: {Builder, Shell}})
live.connect()
