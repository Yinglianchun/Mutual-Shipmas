import {test} from 'node:test'
import assert from 'node:assert/strict'
import {sources,fetchSource} from './news-sources.js'

const source={source:'Fixture',topic:'space',lang:'zh',url:'https://example.org/feed'}
const read=xml=>fetchSource(source,{fetch:async()=>new Response(xml)})
const rss=items=>'<rss><channel>'+items+'</channel></rss>'
const item=(url,date,description='一段原文。')=>'<item><title>天文 &amp; 太空</title><link>'+url+'</link><pubDate>'+date+'</pubDate><description>'+description+'</description></item>'

test('each topic has a Chinese and English HTTPS feed',()=>{
 for(const topic of ['space','nature','science','arts','history','digital']){
  for(const lang of ['zh','en'])assert.ok(sources.some(s=>s.topic===topic&&s.lang===lang&&s.url.startsWith('https://')))
 }
})

test('RSS uses actual dates and retains the latest ten distinct HTTPS articles',async()=>{
 const items=Array.from({length:14},(_,i)=>item('https://example.org/'+i,new Date(Date.UTC(2025,1,i+1)).toUTCString()))
 const rows=await read(rss(items.join('')+items[13]+item('javascript:alert(1)','2025-03-10')+
  item('https://example.org/no-date','')+item('https://example.org/future','2999-01-01')+
  item('https://example.org/empty','2025-03-10','<br/>')))
 assert.equal(rows.length,10)
 assert.deepEqual(rows[0],{source:'Fixture',topic:'space',lang:'zh',title:'天文 & 太空',url:'https://example.org/13',
  summary:'一段原文。',body:'一段原文。',publishedAt:Date.UTC(2025,1,14)})
 assert.equal(rows[9].url,'https://example.org/4')
})

test('RSS preserves numeric comparisons in summary and body',async()=>{
 const text='In a trial, 2 &lt; 3 and 5 &gt; 4.'
 const [row]=await read(rss(item('https://example.org/comparison',new Date(Date.UTC(2025,1,15)).toUTCString(),text)))
 assert.equal(row.summary,'In a trial, 2 < 3 and 5 > 4.')
 assert.equal(row.body,'In a trial, 2 < 3 and 5 > 4.')
})

test('RSS keeps compact comparisons inside markup while stripping comments and hidden text',async()=>{
 const text='<![CDATA[<p>观测结果为2<3，5>4。</p><!-- a > b --><style>hide</style><script>ignore()</script>]]>'
 const [row]=await read(rss(item('https://example.org/observation','2025-02-15',text)))
 assert.equal(row.summary,'观测结果为2<3，5>4。')
 assert.equal(row.body,row.summary)
})

test('Atom chooses alternate article link and published time, cleans and limits excerpts',async()=>{
 const [row]=await read('<feed><entry><title>宇宙</title><link rel="self" href="https://example.org/xml"/>'+
  '<link rel="alternate" href="https://example.org/a?x=1&amp;y=2"/><published>2025-01-01T08:00:00+08:00</published>'+
  '<updated>2026-01-01T08:00:00+08:00</updated><summary>&lt;p&gt;'+ '星'.repeat(200)+'&lt;/p&gt;</summary>'+
  '<content><![CDATA[<script>hidden</script><p>火星&#8217;'+ '🪐'.repeat(900)+'</p>]]></content></entry></feed>')
 assert.equal(row.url,'https://example.org/a?x=1&y=2')
 assert.equal(row.publishedAt,Date.UTC(2025,0,1))
 assert.equal(row.summary,'星'.repeat(159)+'…')
 assert.ok(row.body.startsWith('火星’')&&row.body.length<=1200&&row.body.isWellFormed())
})

test('rejects network errors, unsafe XML and oversized streams',async()=>{
 await assert.rejects(fetchSource(source,{fetch:async()=>new Response('',{status:503})}),/unavailable/)
 await assert.rejects(read('<!DOCTYPE rss>'+rss('')),/Unsupported/)
 await assert.rejects(read('<html>not a feed</html>'),/Invalid/)
 await assert.rejects(read('中'.repeat(700000)),/too large/)
 let request
 await fetchSource(source,{fetch:async(url,init)=>{request={url,init};return new Response(rss('<title>Empty feed</title>'))}})
 assert.equal(request.url,source.url)
 assert.equal(request.init.redirect,'error')
 assert.ok(request.init.signal instanceof AbortSignal)
})

test('publisher media and Atom enclosures take precedence over small previews',async()=>{
 const article=media=>item('https://example.org/news/one','2025-01-01').replace('</item>',media+'</item>')
 const [row]=await read(rss(article('<media:group><media:thumbnail url="/small.jpg"/><media:content medium="video" url="/movie"/><media:content medium="image" url="//cdn.test/full?a=1&amp;b=2"/></media:group>')))
 assert.equal(row.imageUrl,'https://cdn.test/full?a=1&b=2')
 const [atom]=await read('<feed><entry><title>A</title><link href="https://example.org/news/one"/><published>2025-01-01</published><summary>B</summary><link rel="enclosure" type="image/jpeg" href="../lead.jpg"/></entry></feed>')
 assert.equal(atom.imageUrl,'https://example.org/lead.jpg')
 const [rssImage]=await read(rss(article('<enclosure type="image/png" url="/art.png"/>')))
 assert.equal(rssImage.imageUrl,'https://example.org/art.png')
 const [thumb]=await read(rss(article('<media:thumbnail url="/preview.webp"/>')))
 assert.equal(thumb.imageUrl,'https://example.org/preview.webp')
})

test('HTML figures and lazy images beat inline art, while trackers and unsafe URLs are skipped',async()=>{
 const article=html=>item('https://example.org/news/one','2025-01-01','Text'+html)
 const [row]=await read(rss(article('<![CDATA[<img src="/other.jpg"><figure><img src="blank.gif" data-src="photo.jpg"></figure>]]>')))
 assert.equal(row.imageUrl,'https://example.org/news/photo.jpg')
 const [inline]=await read(rss(article('&lt;img src=&quot;/lead.jpg&quot;&gt;')))
 assert.equal(inline.imageUrl,'https://example.org/lead.jpg')
 const [empty]=await read(rss(article('<![CDATA[<img src="/logo.png"><img src="/counter" width="1"><img src="data:image/png;base64,abc"><img src="https://user:pass@example.org/private.jpg"><img src="http://example.org/p.jpg">]]>')))
 assert.ok(!('imageUrl' in empty))
})
