// Offsets refer to the original chapter text, independent of CSS columns.
const offsets = new WeakMap()
function offset(doc, node, index) {
    let table = offsets.get(doc)
    if (!table) {
        table = new WeakMap()
        let cursor = 0
        function visit(n) {
            const start = cursor
            if (n.nodeType === 3) cursor += n.length
            else for (const child of n.childNodes) visit(child)
            table.set(n, [start, cursor])
        }
        visit(doc.body)
        offsets.set(doc, table)
    }
    if (node.nodeType === 3) return table.get(node)?.[0] + index
    return index ? table.get(node.childNodes[index-1])?.[1] : table.get(node)?.[0]
}
export function contentSpan(detail, renderer) {
    const section = detail.section?.current ?? renderer.index
    if (!Number.isInteger(section)) return null
    const r = detail.range
    if (!r) return renderer.index == null ? null : {section,start:0,end:1}
    const doc = r.startContainer.ownerDocument
    const start = offset(doc,r.startContainer,r.startOffset)
    const end = offset(doc,r.endContainer,r.endOffset)
    return end > start && r.toString().trim() ? {section,start,end} : null
}

export function pagination(detail, renderer) {
    const {location,section,fraction,time,tocItem}=detail
    const lines=[]
    if (location?.total) {
        lines.push('Pág. lógica '+Math.min(location.current+1,location.total)+' de '+location.total)
    } else if (Number.isInteger(renderer.index)) {
        lines.push('Pág. '+(renderer.index+1)+' de '+renderer.book.sections.length)
    }
    if(Number.isFinite(fraction)) lines.push(Math.round(fraction*100)+'%')
    if(time?.total>0) lines.push('~'+Math.ceil(time.total)+' min restantes')
    const chapter=tocItem?.label || 'Seção '+((section?.current??renderer.index??0)+1)
    const screens=renderer.pages-2
    const local=screens>0?' · Tela '+Math.max(1,Math.min(renderer.page,screens))+' de '+screens:''
    return [chapter+local, lines.join(' · ')]
}
