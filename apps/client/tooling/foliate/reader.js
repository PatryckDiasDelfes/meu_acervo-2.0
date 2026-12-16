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
    if(cfi && cfi !== lastCfi) {lastCfi = cfi; notify({cfi})}
})
let size = 100
function adjust(delta) {
    size = Math.min(200, Math.max(70, size+delta))
    view.renderer.setStyles?.('html {font-size:'+size+'% !important} body {line-height:1.5!important}')
}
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
        adjust(0)
        document.querySelector('#back').onclick = () => view.prev()
        document.querySelector('#forward').onclick = () => view.next()
        document.querySelector('#minus').onclick = () => adjust(-10)
        document.querySelector('#plus').onclick = () => adjust(10)
        await view.init({lastLocation:cfi})
        notify({ready:true})
    } catch {status.textContent='Falha ao abrir';notify({error:true})}
}
if(parent !== window) addEventListener('message', e=>{
    if(e.source === parent && e.data?.bytes) window.start(e.data.cfi,e.data.bytes)
})
