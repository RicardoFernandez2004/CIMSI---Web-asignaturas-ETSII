import { useState } from 'react';

// Tabla + formulario genérico de alta / edición / borrado para el panel de admin.
//  fields:  [{ name, label, type: 'text'|'email'|'number', options?: [{value,label}] }]
//           (si lleva options se pinta como <select>)
//  columns: [{ label, render: (item) => texto }]
//  onCreate(data) / onUpdate(id, data) / onDelete(id): llaman a api.js
//  onChanged(): recarga los datos del panel
//  rowActions: (item) => botones extra opcionales por fila
export default function AdminCrud({ singular, items, fields, columns, onCreate, onUpdate, onDelete, onChanged, rowActions }) {
  const empty = Object.fromEntries(fields.map((f) => [f.name, '']));
  const [form, setForm] = useState(empty);
  const [editingId, setEditingId] = useState(null);
  const [error, setError] = useState(null);
  const [success, setSuccess] = useState(null);
  const [busy, setBusy] = useState(false);

  function handleChange(e) {
    setForm({ ...form, [e.target.name]: e.target.value });
  }

  function startEdit(item) {
    setEditingId(item.id);
    setForm(Object.fromEntries(fields.map((f) => [f.name, item[f.name] ?? ''])));
    setError(null);
    setSuccess(null);
  }

  function reset() {
    setEditingId(null);
    setForm(empty);
  }

  function buildPayload() {
    return Object.fromEntries(
      fields.map((f) => [f.name, f.type === 'number' ? Number(form[f.name]) : form[f.name]])
    );
  }

  async function handleSubmit(e) {
    e.preventDefault();
    setError(null);
    setSuccess(null);
    setBusy(true);
    try {
      if (editingId) {
        await onUpdate(editingId, buildPayload());
        setSuccess(`${singular} actualizado.`);
      } else {
        await onCreate(buildPayload());
        setSuccess(`${singular} creado.`);
      }
      reset();
      await onChanged();
    } catch (err) {
      setError(err.message);
    } finally {
      setBusy(false);
    }
  }

  async function handleDelete(item) {
    if (!window.confirm(`¿Borrar este elemento (${singular.toLowerCase()})? Esta acción no se puede deshacer.`)) return;
    setError(null);
    setSuccess(null);
    try {
      await onDelete(item.id);
      if (editingId === item.id) reset();
      setSuccess(`${singular} borrado.`);
      await onChanged();
    } catch (err) {
      setError(err.message);
    }
  }

  return (
    <div>
      <p className="contador">{items.length} registros</p>
      <div style={{ overflowX: 'auto' }}>
        <table className="tabla">
          <thead>
            <tr>
              {columns.map((c) => <th key={c.label}>{c.label}</th>)}
              <th>Acciones</th>
            </tr>
          </thead>
          <tbody>
            {items.map((item) => (
              <tr key={item.id}>
                {columns.map((c) => <td key={c.label}>{c.render(item)}</td>)}
                <td>
                  <div className="acciones">
                    <button type="button" className="btn-secundario" onClick={() => startEdit(item)}>Editar</button>
                    <button type="button" className="btn-peligro" onClick={() => handleDelete(item)}>Borrar</button>
                    {rowActions && rowActions(item)}
                  </div>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <form onSubmit={handleSubmit} className="formulario-resena" style={{ marginTop: '25px' }}>
        <h3>{editingId ? `Editar ${singular.toLowerCase()}` : `Añadir ${singular.toLowerCase()}`}</h3>
        <div className="grid-form">
          {fields.map((f) => (
            <label key={f.name} className="campo">
              {f.label}
              {f.options ? (
                <select name={f.name} value={form[f.name]} onChange={handleChange} required>
                  <option value="">— Selecciona —</option>
                  {f.options.map((o) => <option key={o.value} value={o.value}>{o.label}</option>)}
                </select>
              ) : (
                <input name={f.name} type={f.type ?? 'text'} value={form[f.name]} onChange={handleChange} required />
              )}
            </label>
          ))}
        </div>

        {error && <p className="error">{error}</p>}
        {success && <p className="exito">{success}</p>}

        <div className="acciones">
          <button type="submit" className="btn-enviar" disabled={busy}>
            {busy ? 'Guardando…' : editingId ? 'Guardar cambios' : `Crear ${singular.toLowerCase()}`}
          </button>
          {editingId && <button type="button" className="btn-secundario" onClick={reset}>Cancelar</button>}
        </div>
      </form>
    </div>
  );
}
