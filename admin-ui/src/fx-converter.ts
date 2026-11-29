function parseRate(rate:string){
 if(!/^\d{1,12}(?:\.\d{1,6})?$/.test(rate))return null;
 const [whole,fraction='']=rate.split('.');
 return BigInt(whole+fraction.padEnd(6,'0'))||null;
}

function formatHundredths(amount:bigint){
 return (amount/100n).toLocaleString('en-US')+'.'+String(amount%100n).padStart(2,'0');
}

/** Calculator arithmetic for the settings preview. Checkout prices come from the API. */
export function previewLakForUsd(usd:string,rate:string):string|null{
 const multiplier=parseRate(rate);
 if(multiplier===null||!/^\d{1,7}(?:\.\d{1,2})?$/.test(usd))return null;
 const [whole,fraction='']=usd.split('.');
 const cents=BigInt(whole)*100n+BigInt(fraction.padEnd(2,'0'));
 return formatHundredths((cents*multiplier+500_000n)/1_000_000n);
}

export function previewFxDifference(rate:string,referenceRate:string){
 const draft=parseRate(rate),reference=parseRate(referenceRate);
 if(draft===null||reference===null)return null;
 const difference=draft-reference;
 const direction=difference===0n?'equal':difference>0n?'higher':'lower';
 const magnitude=difference<0n?-difference:difference;
 const sign=direction==='higher'?'+':direction==='lower'?'-':'';
 return {
  direction,
  reference:formatHundredths((reference+5_000n)/10_000n),
  difference:sign+formatHundredths((magnitude+5_000n)/10_000n),
  percent:sign+formatHundredths((magnitude*10_000n+reference/2n)/reference),
 } as const;
}
