import base64, hashlib, io, zipfile
from pathlib import Path
from playwright.sync_api import sync_playwright
folder = Path('assets/foliate')
js = (folder/'reader.js').read_text()
html = (folder/'shell.html').read_text().replace('HASH',base64.b64encode(hashlib.sha256(js.encode()).digest()).decode()).replace('ACCENT','#306030').replace('SOURCE',js)
data=io.BytesIO()
with zipfile.ZipFile(data,'w',zipfile.ZIP_DEFLATED) as book:
    book.writestr('mimetype','application/epub+zip')
    book.writestr('META-INF/container.xml','<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="book.opf" media-type="application/oebps-package+xml"/></rootfiles></container>')
    book.writestr('book.opf','<package xmlns="http://www.idpf.org/2007/opf" version="3.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>Teste</dc:title><dc:language>pt</dc:language></metadata><manifest><item id="s" href="chapter.xhtml" media-type="application/xhtml+xml"/></manifest><spine><itemref idref="s"/></spine></package>')
    book.writestr('chapter.xhtml','<html xmlns="http://www.w3.org/1999/xhtml"><head><title>Teste</title></head><body><script>top.postMessage("unsafe","*")</script>'+('<p>Capítulo de demonstração.</p>'*150)+'</body></html>')
    book.writestr('unused.bin',bytes(1024*1024),compress_type=zipfile.ZIP_STORED)
with sync_playwright() as pw:
    b=pw.chromium.launch(executable_path='/usr/bin/chromium',args=['--no-sandbox'])
    p=b.new_page(viewport={'width':380,'height':700})
    p.on('console',lambda msg:print(msg.text[:120]))
    p.on('pageerror',lambda error:print(error))
    p.route('https://reader.test/', lambda route: route.fulfill(content_type='text/html',body='<iframe sandbox="allow-scripts allow-same-origin" width="360" height="640"></iframe>'))
    p.goto('https://reader.test/')
    p.evaluate("""([html,b64])=>{
       window.events=[]
       window.onmessage=e=>events.push(e.data)
       const f=document.querySelector('iframe')
       f.onload=()=>f.contentWindow.postMessage({bytes:Uint8Array.from(atob(b64),c=>c.charCodeAt(0))},'*')
       f.srcdoc=html
    }""",[html,base64.b64encode(data.getvalue()).decode()])
    p.wait_for_timeout(1200)
    print(p.evaluate('events'))
    host=p.frames[1]
    def tap_center():
        bounds=p.locator('iframe').bounding_box()
        p.mouse.click(bounds['x']+bounds['width']/2,bounds['y']+bounds['height']/2)
        p.wait_for_timeout(100)
    original_cfi=p.evaluate("events.map(x=>JSON.parse(x).cfi).filter(Boolean).at(-1)")
    assert not host.locator('nav').is_visible()
    tap_center()
    assert host.locator('nav').is_visible()
    tap_center()
    assert not host.locator('footer').is_visible()
    tap_center()
    first=p.evaluate("events.map(x=>JSON.parse(x).cfi).filter(Boolean).at(-1)")
    assert first==original_cfi
    assert 'de' in host.locator('output').inner_text()
    assert 'Tela' in host.locator('#chapter').inner_text()
    assert p.evaluate("events.some(e=>JSON.parse(e).chapter?.includes('Seção'))")
    assert p.evaluate("events.some(x=>JSON.parse(x).visible?.end>0)")
    animated="document.querySelector('foliate-view').renderer.hasAttribute('animated')"
    assert host.evaluate(animated)
    host.evaluate('''()=>{
        const r=document.querySelector('foliate-view').renderer
        window.offsets=[]
        r.addEventListener('scroll',()=>offsets.push(r.start))
    }''')
    host.locator('#forward').click(timeout=2000)
    p.wait_for_timeout(500)
    assert host.evaluate('new Set(offsets).size > 1')
    p.emulate_media(reduced_motion='reduce')
    p.wait_for_function("!document.querySelector('iframe').contentDocument.querySelector('foliate-view').renderer.hasAttribute('animated')",timeout=2000)
    host.locator('#back').click()
    p.wait_for_timeout(250)
    assert p.evaluate("events.map(x=>JSON.parse(x).cfi).filter(Boolean).at(-1)")==first
    p.emulate_media(reduced_motion='no-preference')
    p.wait_for_function("document.querySelector('iframe').contentDocument.querySelector('foliate-view').renderer.hasAttribute('animated')",timeout=2000)
    host.locator('#forward').click()
    p.wait_for_timeout(500)
    print(p.evaluate('events'))
    assert p.evaluate("""!events.includes('unsafe') && new Set(events.map(x=>JSON.parse(x).cfi).filter(Boolean)).size>=2""")
    last=p.evaluate("events.map(e=>JSON.parse(e).cfi).filter(Boolean).at(-1)")
    p.evaluate("""([html,b64,cfi])=>{
       window.events=[]
       const f=document.querySelector('iframe')
       f.onload=()=>f.contentWindow.postMessage({bytes:Uint8Array.from(atob(b64),c=>c.charCodeAt(0)),cfi},location.origin)
       f.srcdoc=html
    }""",[html,base64.b64encode(data.getvalue()).decode(),last])
    p.wait_for_timeout(900)
    assert p.evaluate("events.some(e=>JSON.parse(e).ready)")
    assert p.evaluate("events.map(e=>JSON.parse(e).cfi).filter(Boolean).at(-1)")==last
    print('Retomada confirmada')
    host=p.frames[1]
    tap_center()
    assert host.locator('#theme').is_visible()
    assert host.locator('#more').is_visible()
    assert host.evaluate("document.querySelector('nav').scrollWidth === document.querySelector('nav').clientWidth")
    host.locator('#markers').click()
    assert 'Nenhuma página marcada' in host.locator('#results').inner_text()
    host.locator('#bookmark').click()
    assert host.locator('#bookmark').inner_text()=='Remover marcador'
    assert host.locator('#results [aria-current=location]').count()==1
    host.locator('#bookmark').click()
    host.locator('#close').click()
    host.locator('#more').click()
    host.locator('#meter').click()
    p.wait_for_function("events.some(e=>JSON.parse(e).meter)",timeout=2500)
    host.locator('#more').click()
    host.locator('#speak').click(timeout=3000)
    p.wait_for_function("events.some(e=>JSON.parse(e).speak?.includes('Capítulo'))",timeout=2500)
    host.locator('#more').click()
    host.locator('#stop').click()
    host.evaluate("""()=>{
        const doc=document.querySelector('foliate-view').renderer.getContents()[0].doc
        const r=doc.createRange()
        r.selectNodeContents(doc.querySelectorAll('p')[12])
        doc.getSelection().removeAllRanges()
        doc.getSelection().addRange(r)
    }""")
    host.locator('#dict').click(timeout=2500)
    host.locator('#translate').click()
    p.wait_for_function("events.filter(e=>JSON.parse(e).lookup).length===2",timeout=2000)
    host.locator('#mark').click(timeout=2500)
    host.locator('textarea').fill('Teste de nota')
    host.get_by_text('Salvar destaque').click()
    p.wait_for_function("events.some(e=>JSON.parse(e).mark?.note==='Teste de nota')")
    host.locator('#more').click()
    host.locator('#notes').click()
    assert 'Teste de nota' in host.locator('#results').inner_text()
    host.locator('#close').click()
    host.locator('#find').click()
    host.locator('#tools input[type=search]').fill('Capítulo')
    host.locator('#tools input[type=search]').press('Enter')
    host.locator('#results button').first.wait_for(timeout=3000)
    assert 'Capítulo' in host.locator('#results mark').first.inner_text()
    print('Voz solicitada, nota e pesquisa confirmadas')
    import json
    mark=p.evaluate("events.map(e=>JSON.parse(e).mark).find(Boolean)")
    mark['index']=-1 # Legacy EPUB CFIs have no saved section index.
    restored=html.replace('id="state"></script>', 'id="state">'+json.dumps({'marks':[mark]})+'</script>')
    p.evaluate("""([html,b64,cfi])=>{
       window.events=[]
       const f=document.querySelector('iframe')
       f.onload=()=>f.contentWindow.postMessage({bytes:Uint8Array.from(atob(b64),c=>c.charCodeAt(0)),cfi},location.origin)
       f.srcdoc=html
    }""",[restored,base64.b64encode(data.getvalue()).decode(),last])
    p.wait_for_function("events.some(e=>JSON.parse(e).ready)",timeout=4000)
    host=p.frames[1]
    tap_center()
    assert host.evaluate("document.querySelector('foliate-view').renderer.getContents()[0].overlayer.element.querySelectorAll('rect').length>0")
    host.locator('#more').click()
    host.locator('#notes').click()
    assert 'Teste de nota' in host.locator('#results').inner_text()
    host.get_by_text('Exportar notas e destaques').click()
    p.wait_for_function("events.some(e=>JSON.parse(e).export)",timeout=2500)
    host.locator('#more').click()
    host.locator('#notes').click()
    host.get_by_text('Editar nota').click()
    host.get_by_text('Excluir destaque').click()
    p.wait_for_function("events.some(e=>JSON.parse(e).remove)",timeout=2500)
    print('Destaque restaurado, desenhado e excluído')

    host.locator('#theme').click()
    p.wait_for_function("events.map(x=>JSON.parse(x)).filter(x=>'visible' in x).at(-1).visible===null")
    host.locator('#plus').click()
    host.locator('[data-pref=font] button').nth(1).click()
    host.locator('#layoutTab').click()
    host.locator('[data-pref=margins] button').nth(2).click()
    host.locator('[data-pref=spacing] button').nth(2).click()
    host.locator('[data-pref=align] button').nth(2).click()
    host.locator('[data-pref=flow] button').nth(1).click()
    assert host.evaluate("document.querySelector('foliate-view').renderer.scrolled")
    assert not host.locator('#turnOptions').is_visible()
    host.locator('[data-pref=flow] button').first.click()
    for index in [1,2]:
        host.locator('[data-pref=turn] button').nth(index).click()
        assert not host.evaluate(animated)
    host.locator('#paperTab').click()
    host.locator('[data-pref=paper] button').nth(3).click()
    p.wait_for_function("events.map(x=>JSON.parse(x).prefs).filter(Boolean).at(-1)?.paper===3",timeout=3000)
    assert p.evaluate("events.map(x=>JSON.parse(x).prefs).filter(Boolean).at(-1)")==dict(size=110,paper=3,font=1,spacing=2,margins=2,align=2,flow=0,turn=2,dark=True)
    host.locator('#done').click()
    p.wait_for_function("events.some(x=>JSON.parse(x).prefs?.size===110)",timeout=3000)
    p.wait_for_timeout(400)
    assert p.evaluate("events.map(x=>JSON.parse(x).visible).filter(Boolean).at(-1).end>0")
    assert 'Tela' in host.locator('#chapter').inner_text()
    print('Paginação e intervalo válidos após troca de fonte')
    host.locator('#theme').click()
    p.wait_for_timeout(250)
    for width,height in [(320,568),(640,320),(360,640)]:
        p.set_viewport_size({"width":width+24,"height":height+24})
        p.locator('iframe').evaluate('(f,sz)=>{f.width=sz[0];f.height=sz[1]}',[width,height])
        p.wait_for_timeout(120)
        tops=[]
        for tab in ['fontTab','layoutTab','paperTab']:
            host.locator('#'+tab).click()
            tops.append(host.locator('#fontTab').bounding_box()['y'])
            assert host.locator('#settingsBody').evaluate('el=>el.scrollWidth<=el.clientWidth')
        assert max(tops)-min(tops)<1
    host.locator('#resetStyle').click()
    p.wait_for_function("events.map(x=>JSON.parse(x).prefs).filter(Boolean).at(-1)?.paper===0",timeout=3000)
    host.locator('#done').click()
    host.locator('#exit').click()
    p.wait_for_function("events.some(e=>JSON.parse(e).exit)",timeout=2500)
    # Exercise the chunked Android transport, including the legacy decoder.
    for legacy in (False, True):
        p.evaluate("""([html,b64,legacy])=>{
            window.transferred=0
            window.events=[]
            const f=document.querySelector('iframe')
            f.onload=()=>{
                const w=f.contentWindow
                const raw=atob(b64)
                w.flutter_inappwebview={callHandler:async (name,offset,length)=>{
                    if(name!=='range'||length>524288||offset<0||offset+length>raw.length) throw Error()
                    window.transferred+=length
                    return btoa(raw.slice(offset,offset+length))
                }}
                if(legacy) w.Uint8Array.fromBase64=undefined
                w.start(null,raw.length)
            }
            f.srcdoc=html
        }""",[html,base64.b64encode(data.getvalue()).decode(),legacy])
        p.wait_for_function("events.some(e=>JSON.parse(e).ready)",timeout=5000)
        assert p.evaluate("events.some(e=>JSON.parse(e).visible?.end>0)")
        assert 0 < p.evaluate("window.transferred") < 131072
    print('EPUB aberto pelos dois decodificadores em blocos')
