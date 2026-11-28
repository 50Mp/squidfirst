import {refreshAll} from '../api';
import {StitchIcon} from './stitch-icon';
import './order-detail-read-notice.css';

// Error banner from Stitch ab39773350044097b1efe12e3b15830f.
export function OrderDetailReadNotice({error, cached = false, retrying = false}: {
  error: string;
  cached?: boolean;
  retrying?: boolean;
}) {
  return <div className="order-detail-read-notice" role="alert">
    <div className="order-detail-read-heading">
      <div className="order-detail-read-icon"><StitchIcon name="wifi_off" size={22}/></div>
      <div>
        <h2>โหลดข้อมูลไม่สำเร็จ</h2>
        <p>{error}</p>
      </div>
    </div>
    <div className="order-detail-read-actions">
      {cached && <span>กำลังแสดงข้อมูลที่โหลดไว้ก่อนหน้า</span>}
      <button type="button" disabled={retrying} onClick={refreshAll}>
        <StitchIcon name="refresh" size={16}/>{retrying ? 'กำลังลองใหม่…' : 'ลองใหม่'}
      </button>
    </div>
  </div>;
}
