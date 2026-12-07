import {StitchIcon} from './stitch-icon';
import {useState} from 'react';

import {previewFxDifference,previewLakForUsd} from '../fx-converter';

interface FxExampleProps {readonly rate:string;readonly referenceRate?:string;readonly disabled?:boolean}
const quickAmounts=['5','10','20','50','100'];
const rateComparisonText={higher:'สูงกว่าเรท LFX',lower:'ต่ำกว่าเรท LFX',equal:'เท่ากับเรท LFX'};

export function FxExample({rate,referenceRate,disabled=false}:Readonly<FxExampleProps>){
 const [amount,setAmount]=useState('10'),result=previewLakForUsd(amount,rate);
 const rateLabel=previewLakForUsd('1',rate);
 const comparison=referenceRate?previewFxDifference(rate,referenceRate):null;
 return <section className="fx-example" aria-label="แปลงสกุลเงิน">
  <div className="fx-example-heading">
   <h3><StitchIcon name="calculate" size={16}/>กล่องทดสอบคำนวณสด</h3>
   {rateLabel&&<strong>1 USD = {rateLabel} LAK</strong>}
  </div>
  <div className="fx-example-card">
   <div className="fx-example-values">
    <div><output role="status" aria-label="ผลคำนวณตัวอย่าง">{result?result+' LAK':'กรอกจำนวนและเรทที่ถูกต้อง'}</output><small>คำนวณจากเรทที่เลือก</small></div>
    <span aria-hidden="true">=</span>
    <label className="field">
     <span className="fx-usd-label">จำนวน USD</span>
     <span className="fx-usd-amount"><span className="fx-usd-currency" aria-hidden="true">$</span><span className="fx-usd-number" data-amount={amount}><input aria-label="จำนวน USD" inputMode="decimal" value={amount} onChange={e=>setAmount(e.target.value)} disabled={disabled}/></span><span className="fx-usd-currency fx-usd-unit" aria-hidden="true">USD</span></span>
     <small className="fx-usd-caption" aria-hidden="true">ยอดตั้งต้นทดสอบ</small>
    </label>
   </div>
   {comparison&&<section className="fx-example-comparison" aria-label="ส่วนต่างจากเรท LFX">
    <div><span>เทียบเรท LFX ล่าสุดที่บันทึก ({comparison.reference})</span><strong>{comparison.difference} LAK/USD</strong></div>
    <div className="fx-example-trend">{comparison.direction==='higher'&&<StitchIcon name="trending_up" size={14}/>}<span>{rateComparisonText[comparison.direction]} {comparison.percent}%</span></div>
   </section>}
  </div>
  <div className="fx-quick-amounts" role="group" aria-label="ทดสอบยอด USD ด่วน">
   <small>กดทดสอบยอด USD ด่วน</small>
   <div>{quickAmounts.map(value=><button type="button" key={value} aria-pressed={amount===value} disabled={disabled} onClick={()=>setAmount(value)}>${value}</button>)}</div>
  </div>
 </section>;
}
