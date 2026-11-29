import {ReadNotice} from '../components/read-notice';
import {GameMark} from '../components/game-art';
import {SupplierIcon} from '../components/supplier-icon';
import freeFireDiamonds from '../free-fire-diamonds.webp';
import mobileLegendsDiamonds from '../mobile-legends-diamonds.webp';
import {useEffect,useLayoutEffect,useRef,useState} from 'react';
import {api,useResource,key,refreshAll,refreshAndWait,navigate,dollars,confirmAction,type Row} from '../api';
import {PageHeader,Panel,Field,Toggle,ErrorBox,Empty,Loading} from '../components';
import {useWideWorkspace} from '../hooks/use-wide-workspace';
import {ArrowLeftRight,Search,Settings2,Store as StoreIcon,X} from 'lucide-react';
export function Games(){
 const {data,error,loading}=useResource<{data:Row[]}>('/games');
 const [failure,setFailure]=useState(''),[busy,setBusy]=useState(false);
 const saving=useRef(false);
 const request=useRef<{signature:string;key:string}|undefined>(undefined);
 const locked=!data||loading||!!error||busy;

 async function toggle(game:Row,enabled:boolean,zone?:Row){
  if(locked||saving.current||zone?.zone==='unspecified')return;
  saving.current=true;
  setBusy(true);
  setFailure('');
  try{
   const path='/games/'+game.id+(zone?'/zones/'+encodeURIComponent(zone.zone):'');
   const input={enabled,expected_revision:zone?.revision??game.revision};
   const signature=JSON.stringify([path,input]);
   if(request.current?.signature!==signature)request.current={signature,key:key()};
   await api(path,'PATCH',{...input,idempotency_key:request.current.key});
   request.current=undefined;
   await refreshAndWait();
  }catch(e){setFailure((e as Error).message);}
  finally{saving.current=false;setBusy(false);}
 }

 return <div className="store-detail game-settings">
  <PageHeader back="/store" title="เกมและโซน" subtitle="ขายเฉพาะเกมและโซนที่ตรวจสอบแล้ว"/>
  <ReadNotice error={error} cached={!!data}/>
  <ErrorBox message={failure}/>
  {loading&&!data?<Loading/>:data?.data.map(game=><Panel key={game.id}>
   <div className="game-settings-heading"><GameMark gameId={game.id} large/><h2>{game.name}</h2></div>
   <Toggle label="เปิดขายเกมนี้" checked={game.enabled} disabled={locked} onChange={enabled=>toggle(game,enabled)}/>
   {game.zones.map((zone:Row)=>{
    const verified=zone.zone!=='unspecified';
    return <div className="zone-line" key={zone.zone}>
     <Toggle label={verified?zone.zone.toUpperCase():'ยังไม่ยืนยันโซน · เปิดขายไม่ได้'} checked={verified&&zone.enabled!==false} disabled={locked||!verified} onChange={enabled=>toggle(game,enabled,zone)}/>
    </div>;
   })}
   {game.zones.length===0&&<p className="footnote">ยังไม่มีแพ็กเกจจากร้านต้นทาง</p>}
  </Panel>)}
 </div>;
}
const catalogPath='/store/products';
const costComparisonTitle='เทียบต้นทุนซัพพลายเออร์';
function gameQuery(game:string,compare:boolean){
 const params=new URLSearchParams();
 if(game)params.set('game',game);
 if(compare)params.set('compare','1');
 return params.size?'?'+params:'';
}
const packageListPath=(game:string,compare=false)=>catalogPath+gameQuery(game,compare);
const packageEditorPath=(game:string,id='new')=>catalogPath+'/'+encodeURIComponent(id)+gameQuery(game,false);
let packageListReturn:{game:string;zone:string;search:string;scrollY:number}|undefined;
const diamondArtwork:Record<string,string>={
 'free-fire':freeFireDiamonds,
 'mobile-legends-bang-bang':mobileLegendsDiamonds,
};

function PackageIcon({game,name}:{game:string;name:string}){
 const image=diamondArtwork[game];
 const diamondPack=/^(?:💎\s*\d|\d.*(?:\bdiamonds?\b|💎))/i.test(name.trim());
 return image&&diamondPack?<img className="package-diamond-icon" src={image} alt="" loading="lazy" width={36} height={36}/>:<GameMark gameId={game}/>;
}

export function Products({compare=false}:{compare?:boolean}){
 const {data,error,loading}=useResource<{data:Row[]}>('/games');
 const games=data?.data??[];
 return <>
  <PageHeader back="/store" title={compare?costComparisonTitle:'เกมและแพ็กเกจ'}/>
  <ReadNotice error={error} cached={!!data}/>
  {loading&&!data?<Loading/>:data&&(games.length?<nav className="package-game-options" aria-label="เลือกเกม">
   {games.map(game=><a key={game.id} href={'#'+packageListPath(game.id,compare)} aria-label={game.name}>
    <GameMark gameId={game.id} large/>
   </a>)}
  </nav>:<Empty title="ยังไม่มีเกมในแค็ตตาล็อก"/>)}
 </>;
}

export function GamePackages({game,compare=false}:{game:string;compare?:boolean}){
 const games=useResource<{data:Row[]}>('/games');
 const resource=useResource<{data:Row[]}>('/products?'+new URLSearchParams({game_id:game}));
 const {data,error,loading}=resource;
 const wide=useWideWorkspace();
 const selected=games.data?.data.find(item=>item.id===game);
 const packages=(data?.data??[]).filter(product=>product.game_id===game);
 const returning=useRef(!compare&&packageListReturn?.game===game?packageListReturn:undefined);
 const [zone,setZone]=useState(returning.current?.zone??'');
 const [search,setSearch]=useState(returning.current?.search??'');
 useLayoutEffect(()=>{
  const position=returning.current;
  if(!position||!selected||!data||loading)return;
  returning.current=undefined;
  if(packageListReturn===position)packageListReturn=undefined;
  window.scrollTo({top:position.scrollY,behavior:'instant'});
 },[selected,data,loading]);
 function rememberListPosition(){packageListReturn={game,zone,search,scrollY:window.scrollY};}
 if(!compare&&selected&&!Array.isArray(selected.required_fields))return <SourceGamePackages game={game} gameError={games.error} gameLoading={games.loading}/>;
 return <>
  <PageHeader back={packageListPath('',compare)} title={compare?costComparisonTitle:'แพ็กเกจขาย'} subtitle={selected?.name}>
   {!compare&&<button className="primary" disabled={!selected||!data||loading||!!error||!!games.error} onClick={()=>{rememberListPosition();navigate(packageEditorPath(game));}}>เพิ่มแพ็กเกจ</button>}
  </PageHeader>
  {selected&&<div className="package-selected-game" aria-label={'เกม '+selected.name}><GameMark gameId={game} large/></div>}
  <ReadNotice error={error} cached={!!data}/>
  <ReadNotice error={games.error} cached={!!games.data}/>
  {(games.loading&&!games.data)||(loading&&!data)?<Loading/>:games.data&&!selected?<Empty title="ไม่พบเกมนี้"/>:selected&&packages.length>0&&<PackageList packages={packages} game={game} compare={compare} gameTitle={selected.name} zones={selected.zones} wide={wide} readOnly={loading||!!error||!!games.error} zone={zone} search={search} onZone={setZone} onSearch={setSearch} onEdit={rememberListPosition}/>}
  {selected&&data&&!packages.length&&!loading&&!games.loading&&!error&&!games.error&&<Panel><Empty title={compare?'ยังไม่มีแพ็กเกจให้เทียบต้นทุน':'ยังไม่มีแพ็กเกจขายในเกมนี้'} text={compare?undefined:'เพิ่มแพ็กเกจและจับคู่กับร้านต้นทางก่อนเปิดขาย'}/></Panel>}
 </>;
}

function SourceGamePackages({game,gameError,gameLoading}:{game:string;gameError:string;gameLoading:boolean}){
 const {data,error,loading}=useResource<{data:Row[]}>('/catalog?'+new URLSearchParams({game_id:game}));
 const offers=data?.data.filter(offer=>offer.game_id===game)??[];
 return <>
  <PageHeader back={catalogPath} title="แพ็กเกจต้นทาง"/>
  <ReadNotice error={error} cached={!!data}/>
  <ReadNotice error={gameError} cached/>
  {loading&&!data?<Loading/>:offers.length>0?<Panel>
   {offers.map(offer=><div className="product-row" key={offer.id}>
    <span className="package-title"><PackageIcon game={game} name={offer.name}/><span><strong>{offer.name}</strong><small>{offer.source_id}{offer.zone!=='unspecified'?' · '+offer.zone.toUpperCase():''}</small></span></span>
    <b>{Number(offer.price).toLocaleString('en-US')} LAK</b>
   </div>)}
  </Panel>:data&&!loading&&!error&&!gameLoading&&!gameError?<Panel><Empty title="ยังไม่มีแพ็กเกจต้นทาง" text="ยังไม่มีข้อมูลแพ็กเกจของเกมนี้ที่เก็บไว้ในระบบ"/></Panel>:null}
 </>;
}

function PackageStock({product,readOnly}:Readonly<{product:Row;readOnly:boolean}>){
 const pending=useRef(false),[busy,setBusy]=useState(false),[error,setError]=useState('');
 async function update(published:boolean){
  if(readOnly||pending.current||published===product.published)return;
  pending.current=true;setBusy(true);setError('');
  try{
   if(!await confirmAction((published?'เปิดขาย ':'หยุดขาย ')+product.name+'?'))return;
   await api('/products/'+encodeURIComponent(product.id),'PATCH',{
    name:product.name,published,use_default_markup:product.use_default_markup,markup_bps:product.markup_bps,
    strategy:product.strategy,fixed_offer_id:product.fixed_offer_id??null,expected_revision:product.revision,idempotency_key:key(),
   });
   await refreshAndWait();
  }catch(e){setError((e as Error).message);}
  finally{pending.current=false;setBusy(false);}
 }
 const label=product.published&&!product.preview?.available?'เผยแพร่แล้ว · ยังขายไม่ได้':'เปิดขายหน้าร้าน';
 return <div className="package-stock"><StoreIcon size={18} aria-hidden="true"/><Toggle label={label} checked={product.published} disabled={readOnly||busy||(!product.published&&!product.preview?.available)} onChange={update}/><ErrorBox message={error}/></div>;
}

interface PackageSupplier {
 readonly name:string;
 readonly enabled:boolean|null;
}

function PackageActions({product,game,suppliers,compare,onEdit}:Readonly<{product:Row;game:string;suppliers:ReadonlyMap<string,PackageSupplier>;compare:boolean;onEdit:()=>void}>){
 const dialog=useRef<HTMLDialogElement>(null);
 const matchedOffers:Row[]=product.zone==='unspecified'?[]:(product.offers??[]).filter((offer:Row)=>offer.game_id===game&&offer.zone===product.zone);
 const offers=matchedOffers.map(offer=>{
  const supplier=suppliers.get(offer.source_id);
  const currency=offer.currency??'LAK';
  const unavailable=!offer.active?'เลิกขายที่ร้านต้นทาง'
   :supplier?.enabled===false?'ร้านปิดใช้งาน'
   :supplier?.enabled!==true?'ยังตรวจสถานะร้านไม่ได้'
   :currency!=='LAK'?'สกุลเงินนี้ยังใช้คำนวณราคาขายไม่ได้'
   :'';
  return {offer,currency,name:supplier?.name??offer.source_id,unavailable};
 }).sort((a,b)=>Number(Boolean(a.unavailable))-Number(Boolean(b.unavailable)));
 return <div className="package-actions">
  <button className="quiet" aria-label={'เทียบต้นทุน '+product.name} onClick={()=>dialog.current?.showModal()}><ArrowLeftRight size={16}/>เทียบต้นทุน</button>
  {!compare&&<a href={'#'+packageEditorPath(game,product.id)} className="primary" aria-label={'ตั้งราคา '+product.name} onClick={event=>{if(!event.ctrlKey&&!event.metaKey&&!event.shiftKey&&!event.altKey)onEdit();}}><Settings2 size={16}/>ตั้งราคา</a>}
  <dialog className="receipt-dialog package-cost-dialog" ref={dialog} aria-label="เทียบต้นทุนซัพพลายเออร์" onClick={event=>{if(event.target===event.currentTarget)dialog.current?.close();}}>
   <header><div><h2>เทียบต้นทุนซัพพลายเออร์</h2><small>{product.name} · {product.zone.toUpperCase()}</small></div><button type="button" className="quiet icon-button" aria-label="ปิดเทียบต้นทุน" onClick={()=>dialog.current?.close()}><X size={18}/></button></header>
   {offers.length?<ul>{offers.map(({offer,currency,name,unavailable})=><li key={offer.id}>
    <SupplierIcon id={offer.source_id} name={name}/>
    <span className="package-cost-supplier"><strong>{name}</strong><small>{offer.name}{unavailable?' · '+unavailable:''}</small></span>
    <b>{Number(offer.price).toLocaleString('en-US')} {currency}</b>
   </li>)}</ul>:<p className="muted">ยังไม่มีแพ็กเกจต้นทางที่จับคู่</p>}
  </dialog>
 </div>;
}

function PackageList({packages,game,gameTitle,zones:gameZones,wide,readOnly,compare,zone,search,onZone,onSearch,onEdit}:Readonly<{packages:Row[];game:string;gameTitle:string;zones:Row[];wide:boolean;readOnly:boolean;compare:boolean;zone:string;search:string;onZone:(zone:string)=>void;onSearch:(search:string)=>void;onEdit:()=>void}>){
 const sourceList=useResource<{data:{id:string;name:string;enabled:boolean}[]}>('/sources');
 const suppliers=new Map<string,PackageSupplier>(sourceList.data?.data.map(source=>[
  source.id,{name:source.name,enabled:sourceList.error?null:source.enabled},
 ]));
 const zones=new Set<string>(gameZones.map(item=>item.zone).filter(value=>value!=='unspecified'));
 for(const product of packages)if(product.zone&&product.zone!=='unspecified')zones.add(product.zone);
 const query=search.trim().toLocaleLowerCase('th');
 const visible=packages.filter(product=>
  (!zone||product.zone===zone)&&(!query||[product.name,product.id].some(value=>String(value).toLocaleLowerCase('th').includes(query))),
 );
 function reset(){onZone('');onSearch('');}
 return <div className="mobile-products">
  <div className="search-bar"><Search size={18}/><input type="search" aria-label="ค้นหาแพ็กเกจ" placeholder="ค้นหาแพ็กเกจ…" value={search} onChange={event=>onSearch(event.target.value)}/></div>
  {zones.size>0&&<section className="mobile-product-filters" aria-label="ตัวกรองโซน"><h2>โซน</h2><div className="mobile-product-chips"><button aria-pressed={!zone} onClick={()=>onZone('')}>ทุกโซน</button>{Array.from(zones).sort().map(value=><button key={value} aria-pressed={zone===value} onClick={()=>onZone(value)}>{value.toUpperCase()}</button>)}</div></section>}
  <div className="mobile-product-results" aria-live="polite"><h2>{gameTitle} — {zone?'แพ็กเกจโซน '+zone.toUpperCase():'ทุกแพ็กเกจ'}</h2><span>{visible.length} รายการ</span></div>
   {visible.length?(wide?<div className="package-table-scroll" role="region" aria-label="ตารางแพ็กเกจ" tabIndex={0}><table>
    <thead><tr><th scope="col">เกมและแพ็กเกจ</th><th scope="col">โซน</th><th scope="col">ราคาขาย</th><th scope="col">ต้นทุน</th><th scope="col">ซัพพลายเออร์</th><th scope="col">กำไรขั้นต้น</th><th scope="col">สถานะ</th><th scope="col">ดำเนินการ</th></tr></thead>
    <tbody>{visible.map(product=>{const quote=product.preview;return <tr key={product.id}>
     <th scope="row"><span className="package-title"><PackageIcon game={game} name={product.name}/><strong>{product.name}</strong></span></th>
     <td>{product.zone.toUpperCase()}</td><td>{dollars(quote?.details?.price_usd)}</td><td>{Number.isFinite(quote?.cost_lak)?Number(quote.cost_lak).toLocaleString('en-US')+' LAK':'—'}</td><td>{quote?.source_id?suppliers.get(quote.source_id)?.name??quote.source_id:'—'}</td><td>{dollars(quote?.estimated_gross_profit_usd)}</td>
     <td><PackageStock product={product} readOnly={readOnly||compare}/></td><td><PackageActions product={product} game={game} suppliers={suppliers} compare={compare} onEdit={onEdit}/></td>
    </tr>;})}</tbody>
   </table></div>:<div className="mobile-product-list">{visible.map(product=>{
    const quote=product.preview;
    return <article className="mobile-product-card" key={product.id}>
     <div className="package-title"><PackageIcon game={game} name={product.name}/><div>{product.zone&&<div className="mobile-product-meta"><span>โซน: {product.zone.toUpperCase()}</span><small title={product.id}>{product.id}</small></div>}<h3>{product.name}</h3></div></div>
     <PackageStock product={product} readOnly={readOnly||compare}/>
     <dl className="mobile-product-price">
      <div><dt>ราคาขาย</dt><dd>{dollars(quote?.details?.price_usd)}</dd></div>
      <div><dt>ต้นทุน</dt><dd>{Number.isFinite(quote?.cost_lak)?Number(quote.cost_lak).toLocaleString('en-US')+' LAK':'—'}</dd></div>
      <div><dt>กำไรขั้นต้น</dt><dd>{dollars(quote?.estimated_gross_profit_usd)}</dd></div>
     </dl>
     <PackageActions product={product} game={game} suppliers={suppliers} compare={compare} onEdit={onEdit}/>
    </article>;
   })}</div>):<Panel><Empty title="ไม่พบแพ็กเกจที่ตรงกัน"><button className="secondary" onClick={reset}>ล้างตัวกรอง</button></Empty></Panel>}
 </div>;
}
export function ProductEditor({id,initialGame=''}:{id?:string;initialGame?:string}){
 const listPath='/products'+(initialGame?'?'+new URLSearchParams({game_id:initialGame}):'');
 const all=useResource(listPath),games=useResource('/games'),[game,setGame]=useState(initialGame||'free-fire'),[zone,setZone]=useState('th'),[name,setName]=useState(''),[ids,setIds]=useState<string[]>([]),[defaultMarkup,setDefaultMarkup]=useState(true),[markup,setMarkup]=useState('10'),[published,setPublished]=useState(false),[strategy,setStrategy]=useState('auto_cheapest'),[fixed,setFixed]=useState(''),[confirmed,setConfirmed]=useState(false),[error,setError]=useState(''),[busy,setBusy]=useState(false),[preview,setPreview]=useState<Row|null>(null),base=useRef<Row|null>(null),previewVersion=useRef(0),[conflict,setConflict]=useState(false);
 const product=all.data?.data.find((p:Row)=>p.id===id&&(!initialGame||p.game_id===initialGame)),back=packageListPath(initialGame||product?.game_id||'');
 const offerGame=product?.game_id??game,offerZone=product?.zone??zone;
 const catalog=useResource(id&&!product?null:'/catalog?'+new URLSearchParams({game_id:offerGame,zone:offerZone}));
 const saving=useRef(false);
 const saveRequest=useRef<{signature:string;key:string}|undefined>(undefined);
 function assignProduct(value:Row){base.current=value;setConfirmed(true);setName(value.name);setGame(value.game_id);setZone(value.zone);setIds(value.offer_ids);setDefaultMarkup(value.use_default_markup);setMarkup(String(value.markup_bps/100));setPublished(value.published);setStrategy(value.strategy);setFixed(value.fixed_offer_id??'');setPreview(null);setConflict(false);setError('');}useEffect(()=>{if(product&&!base.current)assignProduct(product);},[product]);useEffect(()=>{previewVersion.current++;setPreview(null);},[markup,defaultMarkup,strategy,fixed,ids,product?.revision]);async function reloadProduct(){if(!await confirmAction('โหลดข้อมูลล่าสุดและทิ้งการแก้ไขที่ยังไม่บันทึก?'))return;try{const fresh=(await api(listPath)).data.find((p:Row)=>p.id===id&&(!initialGame||p.game_id===initialGame));if(fresh)assignProduct(fresh);}catch(e:any){setError(e.message);}}
 async function save(){
  if(unavailable||saving.current)return;
  saving.current=true;
  setBusy(true);
  try{
   if(published&&!await confirmAction('เผยแพร่แพ็กเกจนี้สำหรับออเดอร์ใหม่?'))return;
   setError('');
   const common={name,published,use_default_markup:defaultMarkup,markup_bps:Math.round(Number(markup)*100),offer_ids:ids,confirmed_equivalent:confirmed};
   const input=id
    ? {...common,strategy,fixed_offer_id:fixed||null,expected_revision:base.current?.revision}
    : {...common,game_id:game,zone};
   const signature=JSON.stringify(input);
   if(saveRequest.current?.signature!==signature)saveRequest.current={signature,key:key()};
   await api(id?'/products/'+id:'/products',id?'PATCH':'POST',{...input,idempotency_key:saveRequest.current.key});
   saveRequest.current=undefined;
   refreshAll();
   navigate(packageListPath(product?.game_id??game));
  }catch(e:any){setError(e.message);if(e.status===409)setConflict(true);}
  finally{saving.current=false;setBusy(false);}
 }
 const offers=[...new Map<string,Row>([...(product?.offers??[]),...(catalog.data?.data??[])].map((o:Row)=>[o.id,o] as [string,Row])).values()].filter(o=>o.game_id===offerGame&&o.zone===offerZone&&(o.active||ids.includes(o.id)));async function showPreview(){if(unavailable)return;setError('');const request=++previewVersion.current;try{const result=await api('/products/'+id+'/preview','POST',{markup_bps:Math.round(Number(markup)*100),use_default_markup:defaultMarkup,strategy,fixed_offer_id:fixed||null,offer_ids:ids});if(request===previewVersion.current)setPreview(result);}catch(e:any){if(request===previewVersion.current)setError(e.message);}}const quote=preview??product?.preview;const readError=all.error||games.error||catalog.error,readLoading=all.loading||games.loading||catalog.loading,loaded=!!all.data&&!!games.data&&!!catalog.data,unavailable=!games.data?.data.some((item:Row)=>item.id===offerGame&&Array.isArray(item.required_fields))||!loaded||!!readError||readLoading||busy||!!id&&!product;
 return <div className="product-editor"><PageHeader back={back} title={id?'ตั้งค่าแพ็กเกจ':'สร้างแพ็กเกจขาย'} /><ReadNotice error={readError} cached={!!all.data||!!games.data||!!catalog.data}/><ErrorBox message={error}/>{readLoading&&!loaded&&<Loading/>}{id&&all.data&&!product&&!all.error&&<Empty title="ไม่พบแพ็กเกจนี้" text="กลับไปเลือกรายการแพ็กเกจอีกครั้ง"/>}{conflict&&<button className="secondary" onClick={reloadProduct}>โหลดข้อมูลล่าสุด</button>}{(!id||product)&&<fieldset className="fx-settings-fields" disabled={unavailable}><Panel title="ข้อมูลแพ็กเกจ"><div className="product-editor-art"><GameMark gameId={offerGame} large/></div><Field label="ชื่อแพ็กเกจบนเว็บ"><input value={name} maxLength={200} onChange={e=>setName(e.target.value)}/></Field><div className="form-grid"><Field label="เกม"><select disabled={!!id||!!initialGame} value={game} onChange={e=>{setGame(e.target.value);setIds([]);}}>{games.data?.data.filter((g:Row)=>Array.isArray(g.required_fields)).map((g:Row)=><option value={g.id} key={g.id}>{g.name}</option>)}</select></Field><Field label="โซน"><input disabled={!!id} value={zone} onChange={e=>{setZone(e.target.value.toLowerCase());setIds([]);}} placeholder="th"/></Field></div><Toggle label="ใช้กำไรเริ่มต้นของร้าน" checked={defaultMarkup} onChange={setDefaultMarkup}/>{!defaultMarkup&&<Field label="บวกจากทุน (%)"><input inputMode="decimal" type="number" min="0" max="100" step="0.01" value={markup} onChange={e=>setMarkup(e.target.value)}/></Field>}{id?<Toggle label="เผยแพร่และเปิดขาย" checked={published} onChange={setPublished}/>:<p className="footnote">สร้างเป็นฉบับร่างก่อน ตรวจราคาแล้วจึงเผยแพร่</p>}</Panel><Panel title={id?'ร้านที่จับคู่ในแพ็กเกจนี้':'เลือกแพ็กเกจที่เทียบกันได้'}>{offers.map((o:Row)=><label className="offer-row" key={o.id}>{<input type="checkbox" checked={ids.includes(o.id)} onChange={e=>{setIds(v=>e.target.checked?[...v,o.id]:v.filter(x=>x!==o.id));setConfirmed(false);setPreview(null);}}/>}<span><strong>{o.name}</strong><small>{o.source_id} · {o.zone.toUpperCase()} · {o.active?o.note:"หยุดขายแล้ว · ยกเลิกเลือกได้"}</small></span><b>{Number(o.price).toLocaleString()} LAK</b></label>)}{loaded&&!readError&&!readLoading&&!offers.length&&<Empty title="ไม่พบแพ็กเกจในโซนนี้"/>}{<label className="check-line"><input type="checkbox" checked={confirmed} onChange={e=>setConfirmed(e.target.checked)}/>ตรวจแล้วว่าแพ็กเกจที่เลือกมีจำนวนเพชร โบนัส และเงื่อนไขตรงกัน</label>}{id&&<><Field label="วิธีเลือกร้าน"><select value={strategy} onChange={e=>setStrategy(e.target.value)}><option value="auto_cheapest">เลือกราคาต่ำสุดจากร้านที่เปิดใช้งาน</option><option value="fixed_offer">ใช้ร้านและแพ็กเกจที่เลือก</option></select></Field>{strategy==='fixed_offer'&&<Field label="แพ็กเกจต้นทาง"><select value={fixed} onChange={e=>setFixed(e.target.value)}><option value="">เลือกแพ็กเกจ</option>{offers.filter((o:Row)=>ids.includes(o.id)).map((o:Row)=><option key={o.id} value={o.id}>{o.source_id} · {o.name}</option>)}</select></Field>}</>}</Panel>{product&&<Panel title="ตัวอย่างราคา"><button className="secondary" onClick={showPreview}>คำนวณจากค่าที่เลือก</button>{quote?.available?<div className="preview-line"><span>{preview?"ราคาจากค่าที่เลือก":"ราคาที่บันทึกอยู่"}<br/><small>ทุน {Number(quote.cost_lak).toLocaleString()} LAK · {quote.source_id}<br/>เรท {quote.lak_per_usd} LAK/USD<br/>บวกจากทุน {quote.markup_bps/100}% · กำไรขั้นต้น {dollars(quote.estimated_gross_profit_usd)}</small></span><strong>{dollars(quote.details.price_usd)}</strong></div>:<p className="muted">ยังคำนวณราคาไม่ได้ ตรวจร้าน โซน และเรทที่เลือก</p>}</Panel>}<button className="primary wide product-editor-save" disabled={unavailable||!name.trim()||(!confirmed||!ids.length)} onClick={save}>บันทึกแพ็กเกจ</button></fieldset>}</div>;
}
