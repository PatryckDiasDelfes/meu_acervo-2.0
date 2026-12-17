import { Overlayer } from './overlayer.js'

export function controls(view, send) {
    const $ = id => document.getElementById(id)
    const dialog = $('tools')
    const list = $('results')
    const initial = JSON.parse($('state').textContent || '{}')
    const marks = new Map((initial.marks ?? []).map(m => [m.value, m]))
    let size = initial.size ?? 100
    let dark = initial.dark ?? false
    let selected, current, revision = 0
    function appearance() {
        const ink = dark ? '#f6f2ec' : '#202023'
        const paper = dark ? '#19191b' : '#ffffff'
        document.body.style.background = paper
        document.body.style.color = ink
        view.renderer.setStyles?.(`html{font-size:${size}%!important}
            html,body{color:${ink}!important;background:${paper}!important}
            body{line-height:1.55!important}${dark?'p,span,li{color:inherit!important}a{color:#a2cfff!important}':''}`)
    }
    function update() { appearance(); send({prefs:{size,dark}}) }
    $('minus').onclick = () => {size=Math.max(70,size-10);update()}
    $('plus').onclick = () => {size=Math.min(200,size+10);update()}
    $('theme').onclick = () => {dark=!dark;update()}
    const bookmarks=new Set(initial.bookmarks??[])
    function bookmarkLabel(){
        $('bookmark').textContent=bookmarks.has(current?.cfi)?'Remover marcador':'Marcar página'
    }
    $('meter').onclick=()=>send({meter:true})
    $('bookmark').onclick=()=>{
        const cfi=current?.cfi
        if(!cfi||cfi.length>4096)return
        if(!bookmarks.delete(cfi))bookmarks.add(cfi)
        bookmarkLabel()
        send({bookmark:cfi})
    }
    $('exit').onclick=()=>send({exit:true})
    function clearSelection(){
        selected=null
        $('selection').hidden=true
    }
    $('dismiss').onclick=clearSelection
    for(const id of ['dict','translate']) $(id).onclick=()=>{
        if(selected)send({lookup:selected.text,translate:id==='translate'})
    }
    function toggle(){
        document.body.classList.toggle('show')
    }
    document.addEventListener('keydown',e=>{
        if(dialog.open)return
        if(e.key==='Escape')send({exit:true})
        if(e.key==='Enter'&&e.target===document.body)toggle()
    })
    $('back').onclick = () => view.prev()
    $('forward').onclick = () => view.next()
    view.addEventListener('relocate', ({detail}) => {
        if (current && current.cfi !== detail.cfi) {clearSelection();send({stop:true})}
        current=detail
        bookmarkLabel()
    })
    const draw = m => view.addAnnotation(m).catch(()=>{})
    view.addEventListener('draw-annotation', ({detail:{annotation,draw}})=>{
        const color=Number.isInteger(annotation.color)
            ? '#'+(annotation.color & 0xffffff).toString(16).padStart(6,'0') : '#f6ae00'
        draw(annotation.type==='underline'?Overlayer.underline:Overlayer.highlight,{color})
    })
    view.addEventListener('create-overlay', ({detail:{index}})=>{
        queueMicrotask(()=>{
            for(const m of marks.values()) if(m.index===index || (m.index===-1 && view.resolveNavigation(m.value)?.index===index)) draw(m)
        })
    })
    view.addEventListener('load',({detail:{doc,index}})=>{
        doc.addEventListener('click',e=>{
            if(e.defaultPrevented || dialog.open || e.target.closest?.('a,button,input,select,textarea,video,audio'))return
            if(!doc.getSelection()?.isCollapsed)return
            if(selected){clearSelection();return}
            const x=(e.clientX+(doc.defaultView.frameElement?.getBoundingClientRect().left??0))/innerWidth
            if(x<0.25)view.prev()
            else if(x>0.75)view.next()
            else toggle()
        })
        let timer
        doc.addEventListener('selectionchange',()=>{
            clearTimeout(timer)
            timer=setTimeout(()=>{
                const s=doc.getSelection()
                if(!s?.rangeCount || s.isCollapsed) return
                const text=s.toString().trim().slice(0,1200)
                if(!text)return
                // An element-only CFI loses the end offset of a whole paragraph.
                const range=s.getRangeAt(0).cloneRange()
                if(range.startContainer.nodeType!==3 || range.endContainer.nodeType!==3){
                    const walker=doc.createTreeWalker(range.commonAncestorContainer,4)
                    let first,last
                    while(walker.nextNode()){
                        const node=walker.currentNode
                        if(!range.intersectsNode(node))continue
                        first??=node
                        last=node
                    }
                    if(!first)return
                    if(range.startContainer.nodeType!==3)range.setStart(first,0)
                    if(range.endContainer.nodeType!==3)range.setEnd(last,last.length)
                }
                selected={value:view.getCFI(index,range),text,index}
                $('selection').hidden=false
            },120)
        })
    })
    function show(title) {
        revision++
        $('heading').textContent=title
        list.replaceChildren()
        if(!dialog.open)dialog.showModal()
    }
    function button(label, action) {
        const b=document.createElement('button')
        b.textContent=label
        b.onclick=action
        list.append(b)
    }
    function edit(m) {
        show('Destaque e nota')
        const quote=document.createElement('blockquote')
        quote.textContent=m.text
        const note=document.createElement('textarea')
        note.placeholder='Escreva uma nota (opcional)'
        note.maxLength=1500
        note.value=m.note ?? ''
        list.append(quote,note)
        button('Salvar destaque',()=>{
            const mark={...m,note:note.value}
            if(JSON.stringify({mark}).length>7500){$('heading').textContent='Reduza o tamanho da nota';return}
            marks.set(m.value,mark)
            send({mark})
            draw(mark)
            $('selection').hidden=true
            selected=null
            dialog.close()
        })
        if(marks.has(m.value))button('Excluir destaque',()=>{
            marks.delete(m.value)
            send({remove:m.value})
            view.deleteAnnotation(m)
            dialog.close()
        })
    }
    $('mark').onclick=()=>{if(selected)edit(marks.get(selected.value)??selected)}
    view.addEventListener('show-annotation',e=>{
        const m=marks.get(e.detail.value)
        if(m)edit(m)
    })
    $('notes').onclick=()=>{
        show('Destaques e notas')
        if(!marks.size&&!bookmarks.size)list.textContent='Selecione texto e toque em Destacar.'
        if(marks.size)button('Exportar notas e destaques',()=>{dialog.close();send({export:true})})
        for(const [i,cfi] of Array.from(bookmarks).entries()){
            button('Marcador '+(i+1),()=>{dialog.close();view.goTo(cfi)})
        }
        for(const m of marks.values()){
            button([m.text,m.note].filter(Boolean).join(' — '),()=>{dialog.close();view.goTo(m.value)})
            button('Editar nota',()=>edit(m))
        }
    }
    $('toc').onclick=()=>{
        show('Sumário')
        function add(items){
            for(const item of items??[]){
                if(item.href)button(item.label,()=>{dialog.close();view.goTo(item.href)})
                add(item.subitems)
            }
        }
        add(view.book.toc)
        if(!list.childElementCount)view.book.sections.forEach((_,i)=>button('Seção '+(i+1),()=>{dialog.close();view.goTo(i)}))
    }
    $('find').onclick=()=>{
        show('Buscar no livro')
        const input=document.createElement('input')
        input.type='search'
        input.placeholder='Palavra ou expressão'
        input.maxLength=100
        list.append(input)
        button('Buscar',async()=>{
            const query=input.value.trim()
            if(!query)return
            show('Buscando…')
            const id=revision
            let count=0
            try {
                for await(const group of view.search({query})){
                    if(revision!==id)return
                    for(const {excerpt,cfi} of group.subitems??[]){
                        button(excerpt.pre+excerpt.match+excerpt.post,()=>{dialog.close();view.goTo(cfi)})
                        if(++count===80)break
                    }
                    if(count===80)break
                    if(group.progress)await new Promise(r=>setTimeout(r,0))
                }
                $('heading').textContent=count===80?'Primeiros 80 resultados':count+' resultado(s)'
            }catch{if(id===revision)$('heading').textContent='Falha na pesquisa'}
        })
        input.focus()
    }
    dialog.onclose=()=>revision++
    $('close').onclick=()=>dialog.close()
    $('speak').onclick=()=>{
        const text=current?.range?.toString().trim()
        if(text)send({speak:text.slice(0,3500)})
        else {show('Sem texto nesta página')}
    }
    $('stop').onclick=()=>send({stop:true})
    return appearance
}
