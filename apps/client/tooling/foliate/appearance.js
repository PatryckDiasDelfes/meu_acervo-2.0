// Only values from these palettes and numeric scales enter the book stylesheet.
const palettes = [
    ['#ffffff','#232324'], ['#f5e9d1','#463726'],
    ['#e1ebdf','#243a31'], ['#19191b','#eeeae3'],
]
const fonts = ['', 'Georgia,serif', 'Arial,sans-serif']
const defaults = {size:100, paper:0, font:0, spacing:1, margins:1, align:0, flow:0, turn:0}
export function appearanceControls(view, send, initial) {
    const $ = id => document.getElementById(id)
    const sheet = $('appearance')
    const prefs = {...defaults, paper:initial.dark ? 3 : 0}
    if(Number.isInteger(initial.size)) prefs.size = Math.min(200, Math.max(70,initial.size))
    const groups = [...sheet.querySelectorAll('[data-pref]')]
    for(const group of groups) {
        const key = group.dataset.pref
        const options = [...group.children]
        if(Number.isInteger(initial[key]) && options[initial[key]]) prefs[key] = initial[key]
        options.forEach((option,index) => option.onclick = () => {
            if(prefs[key] === index)return
            prefs[key] = index
            update()
        })
    }
    const tabs = [...sheet.querySelectorAll('[role=tab]')]
    function select(tab) {
        for(const item of tabs) {
            item.setAttribute('aria-selected',item === tab)
            item.tabIndex = item === tab ? 0 : -1
            $(item.getAttribute('aria-controls')).hidden = item !== tab
        }
        $('settingsBody').scrollTop = 0
    }
    tabs.forEach((tab,i) => {
        tab.onclick = () => select(tab)
        tab.onkeydown = e => {
            if(!['ArrowLeft','ArrowRight'].includes(e.key))return
            e.preventDefault()
            const next=tabs[(i+(e.key==='ArrowRight'?1:-1)+tabs.length)%tabs.length]
            select(next)
            next.focus()
        }
    })
    select(tabs[0])
    $('theme').onclick = () => {
        sheet.showModal()
        tabs.find(t=>t.tabIndex===0).focus({preventScroll:true})
    }
    $('done').onclick = () => sheet.close()
    sheet.onclick = e => {
        const rect=sheet.getBoundingClientRect()
        if(e.target===sheet && (e.clientY<rect.top || e.clientX<rect.left || e.clientX>rect.right))sheet.close()
    }
    $('resetStyle').onclick = () => { Object.assign(prefs,defaults); update() }
    function size(value) {
        prefs.size=Math.min(200,Math.max(70,value))
        update()
    }
    $('minus').onclick = () => size(prefs.size-10)
    $('plus').onclick = () => size(prefs.size+10)
    $('scale').oninput = e => {
        prefs.size=e.target.valueAsNumber
        showSize()
    }
    $('scale').onchange = e => size(e.target.valueAsNumber)
    function showSize(){
        $('percent').textContent = prefs.size+'%'
        $('minus').disabled=prefs.size<=70
        $('plus').disabled=prefs.size>=200
        $('scale').setAttribute('aria-valuetext',prefs.size+'%')
    }
    function update(){
        apply()
        send({prefs:{...prefs,dark:prefs.paper===3}})
    }
    function apply(){
        const {size,paper,font,spacing,margins,align}=prefs
        const [background,ink]=palettes[paper]
        document.body.style.background=background
        document.documentElement.style.background=background
        document.body.style.setProperty('--surface',background)
        document.body.style.color=ink
        const flow=prefs.flow?'scrolled':'paginated'
        if(view.renderer.getAttribute('flow')!==flow)view.renderer.setAttribute('flow',flow)
        document.body.dataset.turn=prefs.turn
        $('turnOptions').hidden=!!prefs.flow
        document.dispatchEvent(new Event('reader-motion'))
        document.body.classList.toggle('night',paper===3)
        for(const group of groups) [...group.children].forEach((item,i)=>
            item.setAttribute('aria-pressed',i===prefs[group.dataset.pref]))
        $('scale').value=size
        showSize()
        const gap=['3%','7%','13%'][margins]
        const renderer=view.renderer
        if(renderer.getAttribute('gap')!==gap)renderer.setAttribute('gap',gap)
        renderer.setStyles?.(`html{font-size:${size}%!important}
            html,body{color:${ink}!important;background:${background}!important}
            body,p,li{line-height:${[1.28,1.55,1.9][spacing]}!important}
            ${font?'body,p,li,blockquote{font-family:'+fonts[font]+'!important}':''}
            ${align?'p{text-align:'+(align===1?'start':'justify')+'!important}':''}
            ${paper?'p,span,li{color:inherit!important}':''}
            ${paper===3?'a{color:#a2cfff!important}':''}`)
    }
    return apply
}
