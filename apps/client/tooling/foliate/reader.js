import {contentSpan,pagination} from './pagination.js'
import {controls} from './controls.js'
import './view.js'
const view = document.querySelector('foliate-view')
const status = document.querySelector('output')
const chapter = document.querySelector('#chapter')
let span, lastSpan, readable=false
function visibility(){
    const visible=!readable || document.hidden || document.querySelector('dialog[open]') ? null : span
    const key=visible ? [visible.section,visible.start,visible.end].join(':') : null
    if(key===lastSpan)return
    lastSpan=key
    notify({visible})
}
document.addEventListener('visibilitychange',visibility)
for(const dialog of document.querySelectorAll('dialog')) new MutationObserver(visibility).observe(dialog,{attributes:true,attributeFilter:['open']})
let lastCfi
const notify = data => {
    const value = JSON.stringify(data)
    if (parent !== window) parent.postMessage(value, window.origin)
    else window.flutter_inappwebview.callHandler('reading', value)
}
view.addEventListener('external-link', event => event.preventDefault())
view.addEventListener('relocate', ({detail}) => {
    const {cfi, fraction, tocItem, section} = detail
    const labels=pagination(detail,view.renderer)
    if(chapter.textContent!==labels[0])chapter.textContent=labels[0]
    if(status.textContent!==labels[1])status.textContent=labels[1]
    span=contentSpan(detail,view.renderer)
    visibility()
    if(cfi && cfi !== lastCfi) {lastCfi = cfi; notify({cfi,progress:fraction,chapter:(tocItem?.label || 'Seção '+((section?.current??view.renderer.index??0)+1)).slice(0,250)})}
})
const appearance=controls(view,notify)
let started = false
function rangeFile(size) {
    const rangeReader = {
        size, initialized:true,
        async readUint8Array(offset, length) {
            if (!Number.isSafeInteger(offset) || !Number.isSafeInteger(length)
                || offset<0 || length<0 || offset+length>size) throw Error('Invalid ZIP range')
            const bytes=new Uint8Array(length)
            for(let i=0;i<length;i+=131072) {
                const n=Math.min(131072,length-i)
                const encoded=await window.flutter_inappwebview.callHandler('range',offset+i,n)
                if(typeof encoded!=='string') throw Error('Missing ZIP data')
                if(Uint8Array.fromBase64) {
                    const block=Uint8Array.fromBase64(encoded)
                    if(block.length!==n) throw Error('Truncated ZIP')
                    bytes.set(block,i)
                } else {
                    const data=atob(encoded)
                    if(data.length!==n) throw Error('Truncated ZIP')
                    for(let j=0;j<n;j++) bytes[i+j]=data.charCodeAt(j)
                }
            }
            return bytes
        }
    }
    return {size,rangeReader,name:'book.epub',type:'application/epub+zip'}
}
window.start = async (cfi, bytes) => {
    if (started) return
    started = true
    try {
        const file = typeof bytes==='number' ? rangeFile(bytes) : new File([bytes], 'book.epub',{type:'application/epub+zip'})

        await view.open(file)
        appearance()
        const {fraction}=JSON.parse(document.getElementById('state').textContent||'{}')
        const target=cfi && view.resolveNavigation(cfi)
        const valid=target && view.book.sections[target.index]
        if(cfi && !valid && !fraction)throw Error('Invalid position')
        await view.init({lastLocation:valid?cfi:fraction?{fraction}:null})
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
        readable=true
        visibility()
    } catch {status.textContent='Falha ao abrir';notify({error:true})}
}
if(parent !== window) addEventListener('message', e=>{
    if(e.source === parent && e.data?.bytes) window.start(e.data.cfi,e.data.bytes)
})
