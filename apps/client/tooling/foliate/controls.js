import {appearanceControls} from './appearance.js'
import { Overlayer } from './overlayer.js'

export function controls(view, send) {
    const $ = id => document.getElementById(id)
    const dialog = $('tools')
    const list = $('results')
    const initial = JSON.parse($('state').textContent || '{}')
    const marks = new Map((initial.marks ?? []).map(m => [m.value, m]))
    const appearance=appearanceControls(view,send,initial)
    $('light').hidden = !initial.nativeBrightness
    if(Number.isFinite(initial.brightness)) $('lightLevel').value=Math.round(initial.brightness*100)
    let lightFrame
    $('lightLevel').oninput = e => {
        const brightness = e.target.valueAsNumber / 100
        cancelAnimationFrame(lightFrame)
        lightFrame = requestAnimationFrame(() => send({brightness}))
    }
    let selected, current, revision = 0
    const bookmarks=new Set(initial.bookmarks??[])
    function bookmarkLabel(){
        const bookmark = $('bookmark')
        if (bookmark) {
            bookmark.textContent = bookmarks.has(current?.cfi)
                ? 'Remover marcador' : 'Marcar página atual'
            bookmark.disabled = !current?.cfi
        }
    }
    $('markers').onclick=()=>{
        show('Marcadores')
        const bookmark = button('',()=>{
            const cfi=current?.cfi
            if(!cfi||cfi.length>4096)return
            if(!bookmarks.delete(cfi))bookmarks.add(cfi)
            send({bookmark:cfi})
            $('markers').click()
            $('bookmark')?.focus()
        })
        bookmark.id='bookmark'
        bookmark.dataset.primary=''
        bookmarkLabel()
        if (!bookmarks.size) empty('Nenhuma página marcada.')
        for(const [i,cfi] of Array.from(bookmarks).entries()){
            const entry=button('Marcador '+(i+1),()=>{dialog.close();view.goTo(cfi)})
            entry.dataset.navigation=''
            if(cfi===current?.cfi)entry.setAttribute('aria-current','location')
        }
    }
    $('more').onclick=()=>{
        show('Ferramentas da leitura')
        const tools=$('secondary-tools').content.cloneNode(true)
        const notes=tools.querySelector('#notes')
        const meter=tools.querySelector('#meter')
        const speak=tools.querySelector('#speak')
        const stop=tools.querySelector('#stop')
        addGroup('Leitura e registro',notes,meter)
        addGroup('Áudio',speak,stop)
        notes.onclick=openNotes
        meter.onclick=()=>{dialog.close();send({meter:true})}
        speak.onclick=()=>{
            const text=current?.range?.toString().trim()
            if(text){dialog.close();send({speak:text.slice(0,3500)})}
            else show('Sem texto nesta página')
        }
        stop.onclick=()=>{dialog.close();send({stop:true})}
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
        if(dialog.open || $('appearance').open)return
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
    function button(label, action, container=list) {
        const b=document.createElement('button')
        b.type='button'
        b.textContent=label
        b.onclick=action
        container.append(b)
        return b
    }
    function empty(message) {
        const paragraph=document.createElement('p')
        paragraph.className='tool-empty'
        paragraph.textContent=message
        list.append(paragraph)
    }
    function addGroup(title,...buttons) {
        const heading=document.createElement('h3')
        heading.className='tool-section'
        heading.textContent=title
        const group=document.createElement('div')
        group.className='tool-group'
        group.append(...buttons)
        list.append(heading,group)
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
    function openNotes(){
        show('Destaques e notas')
        if(!marks.size)empty('Selecione um trecho no livro para criar um destaque ou uma nota.')
        if(marks.size)button('Exportar notas e destaques',()=>{dialog.close();send({export:true})}).dataset.primary=''
        for(const m of marks.values()){
            const row=document.createElement('div')
            row.className='annotation-item'
            button([m.text,m.note].filter(Boolean).join(' — '),()=>{dialog.close();view.goTo(m.value)},row)
            const editButton=button('Editar nota',()=>edit(m),row)
            editButton.setAttribute('aria-label','Editar nota: '+m.text)
            editButton.dataset.secondary=''
            list.append(row)
        }
    }
    $('toc').onclick=()=>{
        show('Sumário')
        function add(items){
            for(const item of items??[]){
                if(item.href){
                    const entry=button(item.label,()=>{dialog.close();view.goTo(item.href)})
                    entry.dataset.navigation=''
                    if(item.href===current?.tocItem?.href)entry.setAttribute('aria-current','location')
                }
                add(item.subitems)
            }
        }
        add(view.book.toc)
        if(!list.childElementCount)view.book.sections.forEach((_,i)=>{
            const entry=button('Seção '+(i+1),()=>{dialog.close();view.goTo(i)})
            entry.dataset.navigation=''
            if(i===current?.section?.current)entry.setAttribute('aria-current','location')
        })
    }
    $('find').onclick=()=>{
        show('Buscar no livro')
        const input=document.createElement('input')
        input.type='search'
        input.placeholder='Palavra ou expressão'
        input.maxLength=100
        const form=document.createElement('div')
        form.className='search-controls'
        const submit=document.createElement('button')
        submit.textContent='Buscar'
        submit.dataset.primary=''
        input.setAttribute('aria-label','Palavra ou expressão')
        form.append(input,submit)
        list.append(form)
        const runSearch=async()=>{
            const query=input.value.trim()
            if(!query)return
            show('Buscando…')
            const id=revision
            let count=0
            try {
                for await(const group of view.search({query})){
                    if(revision!==id)return
                    for(const {excerpt,cfi} of group.subitems??[]){
                        const entry=button('',()=>{dialog.close();view.goTo(cfi)})
                        entry.className='search-result'
                        const match=document.createElement('mark')
                        match.textContent=excerpt.match
                        entry.append(excerpt.pre,match,excerpt.post)
                        if(++count===80)break
                    }
                    if(count===80)break
                    if(group.progress)await new Promise(r=>setTimeout(r,0))
                }
                $('heading').textContent=count===80?'Primeiros 80 resultados':count+' resultado(s)'
            }catch{if(id===revision)$('heading').textContent='Falha na pesquisa'}
            if(revision===id && count===0 && $('heading').textContent==='0 resultado(s)')empty('Nenhum trecho encontrado.')
        }
        submit.onclick=runSearch
        input.onkeydown=event=>{
            if(event.key==='Enter' && !event.isComposing){
                event.preventDefault()
                runSearch()
            }
        }
        input.focus()
    }
    dialog.onclose=()=>revision++
    $('close').onclick=()=>dialog.close()
    return appearance
}
