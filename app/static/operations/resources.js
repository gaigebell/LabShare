// 实现责任人：陈思睿
const form = el('slot');
form.elements.start_at.value = local(1440).slice(0,10) + 'T09:00';
form.elements.end_at.value = local(1440).slice(0,10) + 'T10:00';
handle(form, async body => {
  const result = await api('/resources?' + new URLSearchParams(body));
  el('count').textContent = result.items.filter(i => i.available).length + ' 台可约 / 共 ' + result.items.length + ' 台';
  table('availability', ['编号', '仪器', '当前状态', '当日剩余机时', '剩余样品数', '所选时段'],
    result.items.map(i => [i.asset_no, i.name, state(i.status), hours(i.remaining_seconds),
      i.remaining_samples, i.available ? '可预约' : i.reason]));
});
form.requestSubmit();
