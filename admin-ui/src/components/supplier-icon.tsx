export function SupplierIcon({id,name,shortName}:Readonly<{id:string;name:string;shortName?:string}>){
 const initials=shortName??(id==='jorjee'?'JG':id==='ggxg'?'GG':Array.from(name.trim()).slice(0,2).join('').toLocaleUpperCase());
 return <span className="supplier-icon" data-supplier={id} aria-hidden="true">{initials}</span>;
}
