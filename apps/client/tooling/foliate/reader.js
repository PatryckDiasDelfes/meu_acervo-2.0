import {contentSpan,pagination} from './pagination.js'
import {controls} from './controls.js'
import './view.js'
const view = document.querySelector('foliate-view')
const status = document.querySelector('output')
const chapter = document.querySelector('#chapter')
let span, lastSpan
function visibility(){
    const visible=document.hidden || document.querySelector('#tools').open ? null : span
    const key=visible ? [visible.section,visible.start,visible.end].join(':') : null
    if(key===lastSpan)return
    lastSpan=key
    notify({visible})
}
document.addEventListener('visibilitychange',visibility)
new MutationObserver(visibility).observe(document.querySelector('#tools'),{attributes:true,attributeFilter:['open']})
let lastCfi
const notify = data => {
    const value = JSON.stringify(data)
    if (parent !== window) parent.postMessage(value, window.origin)
    else window.flutter_inappwebview.callHandler('reading', value)
}
view.addEventListener('external-link', event => event.preventDefault())
view.addEventListener('relocate', ({detail}) => {
    const {cfi, fraction, tocItem} = detail
    const labels=pagination(detail,view.renderer)
    if(chapter.textContent!==labels[0])chapter.textContent=labels[0]
    if(status.textContent!==labels[1])status.textContent=labels[1]
    span=contentSpan(detail,view.renderer)
    visibility()
    if(cfi && cfi !== lastCfi) {lastCfi = cfi; notify({cfi,progress:fraction})}
})
const appearance=controls(view,notify)
const parts = []
let started = false
window.part = string => {
    if (started) return
    if (Uint8Array.fromBase64) {
        parts.push(Uint8Array.fromBase64(string))
        return
    }
    const data = atob(string)
    const bytes = new Uint8Array(data.length)
    for (let i = 0; i < data.length; i++) bytes[i] = data.charCodeAt(i)
    parts.push(bytes)
}
window.start = async (cfi, bytes) => {
    if (started) return
    started = true
    try {
        const file = new File(bytes ? [bytes] : parts, 'book.epub',{type:'application/epub+zip'})
        parts.length = 0
        await view.open(file)
        appearance()
        await view.init({lastLocation:cfi})
        // Activate only after restoring the book, so opening never slides.
        const motion = matchMedia('(prefers-reduced-motion: reduce)')
        const renderer = view.renderer
        let fade
        function updateMotion() {
            renderer.toggleAttribute('animated', !motion.matches)
            if (motion.matches) fade?.cancel()
        }
        updateMotion()
        motion.addEventListener('change', updateMotion)
        // Fixed spreads and chapter boundaries replace the document directly.
        let previous = renderer.index ?? renderer.getContents()[0]?.index
        renderer.addEventListener('relocate', ({detail:{index}}) => {
            if (previous !== undefined && previous !== index && !motion.matches) {
                fade?.cancel()
                fade = renderer.animate([{opacity: .72}, {opacity: 1}],
                    {duration: 150, easing: 'ease-out'})
            }
            previous = index
        })
        notify({ready:true})
    } catch {status.textContent='Falha ao abrir';notify({error:true})}
}
if(parent !== window) addEventListener('message', e=>{
    if(e.source === parent && e.data?.bytes) window.start(e.data.cfi,e.data.bytes)
})
