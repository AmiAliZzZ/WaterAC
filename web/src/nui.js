// WaterAC by AmirALiZzZ (github.com/AmirALiZzZ) | AGPL-3.0, see NOTICE
const resource = window.GetParentResourceName ? window.GetParentResourceName() : 'WaterAC'
export const nui = (name, data = {}) =>
  fetch(`https://${resource}/${name}`, { method: 'POST', body: JSON.stringify(data) }).catch(() => {})
