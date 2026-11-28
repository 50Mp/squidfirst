import {StitchIcon} from './stitch-icon';
import './order-list-skeleton.css';

// Mobile Orders Loading, Stitch 2111586844d5479e99dcd10eb3c0df49.
const rows = [
  {id: 112, status: 64, title: '75%', subtitle: '50%', price: 80},
  {id: 128, status: 80, title: '66.67%', subtitle: '40%', price: 96},
  {id: 96, status: 64, title: '80%', subtitle: '33.33%', price: 64},
];

export function OrderFilterSkeleton() {
  return <div className="order-filter-skeleton" aria-hidden="true">
    <div className="order-skeleton-search">
      <StitchIcon name="search" size={20}/>
      <span>กำลังเตรียมข้อมูลค้นหา...</span><i/>
    </div>
    <div className="order-skeleton-chips">
      {[48, 80, 56, 48].map((width, index) => <span key={index}><i style={{width}}/></span>)}
    </div>
  </div>;
}

export function OrderListSkeleton() {
  return <div className="order-list-skeleton" role="status" aria-label="กำลังโหลดออเดอร์">
    <div className="order-skeleton-notice">
      <span className="order-skeleton-spinner"><StitchIcon name="progress_activity" className="order-skeleton-progress" size={18}/></span>
      <div><strong>กำลังโหลดออเดอร์...</strong><p>กำลังดึงข้อมูลล่าสุดจากเซิร์ฟเวอร์ กรุณารอสักครู่</p></div>
    </div>
    <div className="order-skeleton-cards" aria-hidden="true">
      {rows.map(row => <div className="order-skeleton-card" key={row.id}>
        <div className="order-skeleton-top">
          <span className="order-skeleton-dot"/><span style={{width:row.id}}/><span className="order-skeleton-status" style={{width:row.status}}/>
        </div>
        <div className="order-skeleton-product">
          <div className="order-skeleton-game"><StitchIcon name="sports_esports" size={24}/></div>
          <div className="order-skeleton-lines"><span style={{width:row.title}}/><span style={{width:row.subtitle}}/></div>
        </div>
        <div className="order-skeleton-total">
          <div><span/><span style={{width:row.price}}/></div><span className="order-skeleton-action"/>
        </div>
      </div>)}
    </div>
  </div>;
}
