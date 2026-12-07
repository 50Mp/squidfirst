import {StitchIcon} from '../components/stitch-icon';
import {FxExample} from '../components/fx-example';
import {ReadNotice} from '../components/read-notice';
import {useCallback,useEffect,useRef,useState} from 'react';
import {api,useResource,dateTime,key,refreshAll,refreshAndWait,confirmAction,dollars,type Row} from '../api';import {PageHeader,Panel,ErrorBox,Empty,Loading,Field} from '../components';
export {Store} from './store-hub';
export {Sources} from './sources';

interface FxHistoryEntry {
 readonly id:string;
 readonly origin:'lfx'|'manual';
 readonly lak_per_usd:string;
 readonly at:string;
}

export function ExchangeRate(){
 const {data,error,loading}=useResource('/fx'),history=useResource<{data:FxHistoryEntry[]}>('/fx/history'),[mode,setMode]=useState('lfx'),[rate,setRate]=useState(''),[dirty,setDirty]=useState(false),[busy,setBusy]=useState(false),[failure,setFailure]=useState(''),[preview,setPreview]=useState<{data:Row[]}|null>(null),[saved,setSaved]=useState(false),baseRevision=useRef<number>(0);
 const saving=useRef(false);
 const request=useRef<{signature:string;key:string}|undefined>(undefined);
 const previewVersion=useRef(0);
 const clearPreview=useCallback(()=>{
  previewVersion.current++;
  setPreview(null);
 },[]);
 useEffect(()=>{
  if(!data||dirty)return;
  baseRevision.current=data.revision;
  const savedRate=data.rate?.lak_per_usd??'';
  if(data.mode!==mode||savedRate!==rate){
   clearPreview();
   setMode(data.mode);
   setRate(savedRate);
  }
 },[clearPreview,data,dirty,mode,rate]);
 async function save(){
  if(!data||loading||error||saving.current)return;
  saving.current=true;
  setBusy(true);
  try{
   const revision=data.revision;
   const latestRate=activeRate?`${activeMode} ${activeRateText} LAK/USD`:activeMode;
   const draftRate=mode==='manual'?`กำหนดเอง ${rate} LAK/USD`:'LFX อัตโนมัติ';
   const updated=revision!==baseRevision.current?`เรทปัจจุบัน ${latestRate}\nค่าร่าง ${draftRate}\n`:'';
   if(!await confirmAction(updated+'บันทึกเรทสำหรับราคาและออเดอร์ใหม่?\nราคาและเรทของออเดอร์เดิมจะไม่เปลี่ยน'))return;
   setFailure('');
   const input={mode,...mode==='manual'?{rate}:{},revision};
   const signature=JSON.stringify(input);
   if(request.current?.signature!==signature)request.current={signature,key:key()};
   await api('/fx','PATCH',{...input,idempotency_key:request.current.key});
   request.current=undefined;
   clearPreview();
   await refreshAndWait();
   setDirty(false);
   setSaved(true);
  }catch(e:any){setFailure(e.message);}
  finally{saving.current=false;setBusy(false);}
 }
 function cancelDraft(){
  setDirty(false);
  setFailure('');
  clearPreview();
  setSaved(false);
 }
 async function showPreview(){
  if(!data||loading||error||busy)return;
  const version=++previewVersion.current;
  setFailure('');
  try{
   const result=await api<{data:Row[]}>('/fx/preview','POST',{rate});
   if(version===previewVersion.current)setPreview(result);
  }catch(e){
   if(version===previewVersion.current)setFailure((e as Error).message);
  }
 }
 const unavailable=!data||loading||!!error||busy;
 const activeMode=data?.mode==='manual'?'กำหนดเอง':'LFX อัตโนมัติ';
 const activeRate=data?.rate?.lak_per_usd;
 const activeRateText=activeRate?Number(activeRate).toLocaleString('en-US',{maximumFractionDigits:6}):'—';
 const historyRows=history.data?.data.slice(0,12)??[];
 const referenceRate=!history.error?history.data?.data.find(entry=>entry.origin==='lfx')?.lak_per_usd:undefined;
 return <div className="stitch-fx">
  <PageHeader back="/store" backIcon="arrow_back_ios_new" title="อัตราแลกเปลี่ยน (FX Settings)"/>
  <div className="fx-toolbar">
   <span><StitchIcon name="storefront" size={16}/>จัดการร้าน › กำหนดค่าเงิน</span>
   <button className="secondary" onClick={refreshAll}><StitchIcon name="refresh" size={17}/>รีเฟรชหน้าจอ</button>
  </div>
  <ReadNotice error={error} cached={!!data}/>
  <ErrorBox message={failure}/>
  {loading&&!data?<Loading/>:data&&<>
   {data.mode==='manual'&&activeRate&&!error&&<aside className="fx-manual-active" aria-label="เรทกำหนดเองที่ใช้งาน">
    <span className="fx-manual-icon"><StitchIcon name="tune" size={20}/></span>
    <div><div className="fx-manual-heading"><strong>กำลังใช้งานเรทกำหนดเอง</strong><small>Manual Active</small></div>
     <p>ออเดอร์และใบเสนอราคาใหม่ใช้เรทที่บันทึกไว้ 1 USD = {activeRateText} LAK</p>
    </div>
   </aside>}
   <Panel title="รูปแบบการใช้เรท" aside={<small className="fx-mode-badge">ใช้งานอยู่ · {activeMode}</small>}>
    <fieldset className="fx-settings-fields" disabled={unavailable}>
     <legend className="sr-only">ตั้งค่าอัตราแลกเปลี่ยน</legend>
     <div className="mode-options">
      <label className={mode==='lfx'?'selected':''}>
       <input type="radio" name="fx-mode" value="lfx" checked={mode==='lfx'} onChange={()=>{setMode('lfx');setDirty(true);setSaved(false);clearPreview();}}/>
       <span className="fx-mode-copy"><span className="fx-mode-label"><strong>LFX อัตโนมัติ</strong><span className="fx-option-tag" aria-hidden="true">รอบ 15:00–16:00 UTC+7</span></span><small>ใช้เรท USD ที่ดึงมาเก็บล่าสุดตามรอบที่กำหนด</small></span>
      </label>
      <label className={mode==='manual'?'selected':''}>
       <input type="radio" name="fx-mode" value="manual" checked={mode==='manual'} onChange={()=>{setMode('manual');setDirty(true);setSaved(false);clearPreview();}}/>
       <span className="fx-mode-copy"><span className="fx-mode-label"><strong>กำหนดเอง (Manual Override)</strong>{data.mode==='manual'&&<span className="fx-option-tag fx-option-active" aria-hidden="true">กำลังใช้งาน</span>}</span><small>ใช้เรทนี้จนกว่าจะสลับกลับ LFX</small></span>
      </label>
     </div>
    </fieldset>
   </Panel>
   <Panel>
    <div className="fx-card-heading"><h2><StitchIcon name="currency_exchange" size={18}/>เรทแลกเปลี่ยนปัจจุบันในระบบ</h2><span>{activeMode}</span></div>
    <div className="rate-display">
     <strong>1 USD = {activeRateText} LAK</strong>
     <p>กีบลาว (LAK) ต่อ ดอลลาร์สหรัฐ (USD)</p>
    </div>
    <dl className="fx-facts">
     <div><dt><StitchIcon name="schedule" size={15}/>รอบข้อมูล LFX</dt><dd>15:00–16:00 UTC+7</dd></div>
     <div><dt><StitchIcon name="calendar_today" size={16}/>{data.mode==='manual'?'วันที่บันทึกเรท':'วันที่ดึงเรท'}</dt><dd>{dateTime(data.rate?.provided_at??data.rate?.fetched_at)}</dd></div>
    </dl>
   </Panel>
   <Panel>
    <div className="fx-card-heading fx-edit-heading"><h2><span className="fx-edit-icon"><StitchIcon name="tune" size={18}/></span>{mode==='manual'?'ปรับแต่งเรทด้วยตนเอง':'ปรับแต่งเรท'}</h2>{mode==='manual'&&data.mode==='manual'&&<span className="fx-override-badge">เปิดใช้งานอยู่ (Active Override)</span>}</div>
    <fieldset className="fx-settings-fields" disabled={unavailable}>
     <legend className="sr-only">ปรับแต่งและบันทึกเรท</legend>
     {mode==='manual'&&<Field label="อัตราแลกเปลี่ยนกำหนดเอง (LAK ต่อ 1 USD)"><div className="input-suffix fx-rate-input">
      <input aria-label="เรท LAK ต่อ USD" inputMode="decimal" value={rate} onChange={e=>{setRate(e.target.value);setDirty(true);setSaved(false);clearPreview();}}/><span>LAK</span>
     </div></Field>}
     {mode==='lfx'&&data.mode!=='lfx'&&<p className="notice">บันทึกโหมด LFX แล้วโหลดเรทล่าสุดก่อนคำนวณ</p>}
     <FxExample rate={mode==='manual'?rate:data.mode==='lfx'?activeRate??'':''} referenceRate={mode==='manual'?referenceRate:undefined} disabled={unavailable}/>
     <div className="button-row fx-editor-actions">
      {mode==='manual'&&<button className="secondary" onClick={showPreview}>ดูผลต่อราคาขาย</button>}
      <button className="primary fx-inline-save" disabled={unavailable||!dirty} onClick={save}>บันทึกอัตราแลกเปลี่ยน</button>
     </div>
    </fieldset>
    {saved&&<p className="success-line"><StitchIcon name="check_circle" size={16}/>บันทึกเรทแล้ว ออเดอร์เดิมยังใช้เรทเดิม</p>}
   </Panel>
   {preview&&<Panel title="ตัวอย่างราคาก่อน–หลัง">
    {preview.data.length?preview.data.map((p:Row)=><div className="preview-line" key={p.id}>
     <span>{p.name}</span><strong>{dollars(p.before.details?.price_usd)} → {dollars(p.after.details?.price_usd)}</strong>
    </div>):<p className="muted">ยังไม่มีแพ็กเกจที่เผยแพร่ให้คำนวณตัวอย่าง</p>}
   </Panel>}
   <p className="fx-scope-notice"><StitchIcon name="warning" size={20}/><span><strong>ข้อควรทราบ</strong> เรทที่บันทึกจะใช้กับใบเสนอราคาและออเดอร์ใหม่ ออเดอร์เดิมยังใช้เรทเดิมที่บันทึกไว้</span></p>
   <Panel>
    <div className="fx-card-heading"><h2><StitchIcon name="history" size={18}/>ประวัติการปรับเรทล่าสุด</h2>{history.data&&<small className="fx-history-count">{historyRows.length} รายการล่าสุด</small>}</div>
    <ReadNotice error={history.error} cached={!!history.data}/>
    {history.loading&&!history.data?<Loading/>:history.data&&(historyRows.length?<ul className="fx-history-list" aria-label="ประวัติการปรับเรทล่าสุด">{historyRows.map(entry=><li key={`${entry.origin}:${entry.id}`}>
     <div><strong>{Number(entry.lak_per_usd).toLocaleString('en-US',{maximumFractionDigits:6})} LAK</strong><small><time dateTime={entry.at}>{dateTime(entry.at)}</time> · {entry.origin==='lfx'?'ดึงอัตโนมัติ LFX':'บันทึกเรทกำหนดเอง'}</small></div>
     <span className="fx-history-kind">{entry.origin==='lfx'?'Auto':'Manual'}</span>
    </li>)}</ul>:<Empty title="ยังไม่มีประวัติเรท"/>)}
    <a className="secondary fx-audit-link" href="#/store/audit?category=fx&from=fx">ดูกิจกรรมการเปลี่ยนเรท<StitchIcon name="chevron_right" size={16}/></a>
   </Panel>
   <p className="footnote">LFX ไม่ได้ระบุวันเผยแพร่ในข้อมูลที่ดึงมา เวลาที่แสดงคือเวลาดึงข้อมูลของระบบ</p>
   <div className="fx-save-dock">
    <button className="secondary" disabled={busy||!dirty} onClick={cancelDraft}>ยกเลิก</button>
    <button className="primary" disabled={unavailable||!dirty} onClick={save}><StitchIcon name="check_circle" size={20}/>บันทึกการตั้งค่า</button>
   </div>
  </>}
 </div>;
}
