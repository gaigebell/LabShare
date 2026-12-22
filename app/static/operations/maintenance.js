// 实现责任人：陈思睿
const form = el('plan');
let editing = null;

function edit(plan) {
  editing = plan?.id ?? null;
  el('device').disabled = !!plan;
  el('cancelEdit').hidden = !plan;
  el('save').textContent = plan ? '保存修改' : '安排维护';
  if (plan) el('device').value = plan.instrument_id;
  form.elements.start_at.value = plan ? plan.start_at.slice(0, 19) : local(60);
  form.elements.end_at.value = plan ? plan.end_at.slice(0, 19) : local(120);
  form.elements.reason.value = plan?.reason ?? '';
  if (plan) form.elements.start_at.focus();
}

async function refresh() {
  const result = await api('/maintenance');
  devices(result.instruments);
  edit(null);
  table('plans', ['仪器', '开始', '结束', '内容', '进度', '操作'], result.items.map(p => {
    const controls = document.createElement('div');
    controls.className = 'actions';
    if (p.phase === 'PLANNED') controls.append(
      action('修改', () => edit(p)),
      action('撤销', async () => {
        if (!confirm('确认撤销 ' + p.asset_no + ' 在 ' + stamp(p.start_at) + ' 的维护？')) return;
        await api('/maintenance/' + p.id + '/cancel', {method:'POST', body:{}});
        await refresh();
      })
    );
    return [p.asset_no, stamp(p.start_at), stamp(p.end_at), p.reason, state(p.phase), controls];
  }));
}

el('cancelEdit').onclick = () => edit(null);
handle(form, async body => {
  await api('/maintenance' + (editing ? '/' + editing : ''), {method:editing ? 'PATCH' : 'POST', body});
  await refresh();
});
refresh().catch(showError);
