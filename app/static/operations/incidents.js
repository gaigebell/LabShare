// 实现责任人：陈思睿
const form = el('issue');
const processForm = el('resolve');
let record;
async function refresh() {
  const result = await api('/incidents');
  devices(result.instruments);
  el('device').onchange = () => {
    const recent = result.bookings.filter(row => String(row.instrument_id) === el('device').value);
    el('bookingList').replaceChildren(...recent.map(row => new Option(row.booking_no, row.id)));
    form.elements.reservation_id.value = '';
  };
  el('device').onchange();
  table('events', ['仪器', '预约单', '记录时间', '描述', '状态', '处理'], result.items.map(e =>
    [e.asset_no, e.booking_no, stamp(e.reported_at), e.description, state(e.status),
      e.status === 'OPEN' ? action('处理', () => {
        record = e.id;
        el('resolveTitle').textContent = e.asset_no + ' · ' + e.description;
        processForm.hidden = false;
        processForm.reset();
        processForm.elements.resolution.focus();
      }) : e.resolution]));
  table('history', ['时间', '仪器', '事件', '原始记录', '更新后'], result.history.map(h =>
    [stamp(h.changed_at), h.asset_no, h.reason, h.description ?? state(h.old_status),
      h.source_type === 'INCIDENT' ? '已处理' : state(h.new_status)]));
}

handle(form, async body => {
  await api('/incidents', {method:'POST', body});
  form.elements.description.value = '';
  form.elements.reported_at.value = '';
  await refresh();
});
handle(processForm, async body => {
  await api('/incidents/' + record, {method:'PATCH', body});
  processForm.hidden = true;
  await refresh();
});
el('hideResolution').onclick = () => { processForm.hidden = true; };
refresh().catch(showError);
