import {controls} from './controls.js'
import './view.js'
const view = document.querySelector('foliate-view')
const status = document.querySelector('output')
let lastCfi
const notify = data => {
    const value = JSON.stringify(data)
    if (parent !== window) parent.postMessage(value, window.origin)
    else window.flutter_inappwebview.callHandler('reading', value)
}
view.addEventListener('external-link', event => event.preventDefault())
view.addEventListener('relocate', ({detail}) => {
    const {cfi, fraction, tocItem} = detail
    status.textContent = (tocItem?.label ?? '') + (Number.isFinite(fraction) ? ' · '+Math.round(fraction*100)+'%' : '')
    if(cfi && cfi !== lastCfi) {lastCfi = cfi; notify({cfi,progress:fraction})}
})
const appearance=controls(view,notify)
const parts = []
let started = false
window.part = string => parts.push(Uint8Array.from(atob(string),c=>c.charCodeAt(0)))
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
