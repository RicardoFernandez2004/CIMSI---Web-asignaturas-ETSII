import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import AdminCrud from '../components/AdminCrud';
import {
  getDegrees, getSubjects, getReviews, getProfessors, createStaff,
  createDegree, updateDegree, deleteDegree,
  createProfessor, updateProfessor, deleteProfessor,
  createSubject, updateSubject, deleteSubject, assignProfessors,
  deleteReview,
} from '../services/api';

const emptyForm = { name: '', surname: '', email: '', date_of_birth: '', password: '' };

function average(reviews) {
  if (reviews.length === 0) return '—';
  return (reviews.reduce((sum, r) => sum + r.general_rating, 0) / reviews.length).toFixed(1);
}

function calculateStats(degrees, subjects, reviews) {
  const bySubject = subjects
    .map((subject) => {
      const subjectReviews = reviews.filter((r) => r.subject_id === subject.id);
      return { id: subject.id, name: subject.name, count: subjectReviews.length, average: average(subjectReviews) };
    })
    .sort((a, b) => b.count - a.count);

  return {
    degrees: degrees.length,
    subjects: subjects.length,
    reviews: reviews.length,
    anonymous: reviews.filter((r) => r.is_anonymous).length,
    average: average(reviews),
    bySubject,
  };
}

export default function Admin() {
  const [tab, setTab] = useState('resumen');
  const [data, setData] = useState({ degrees: [], subjects: [], professors: [], reviews: [] });
  const [stats, setStats] = useState(null);
  const [error, setError] = useState(null);
  const [assigning, setAssigning] = useState(null);   // asignatura a la que se asignan docentes
  const [selectedProfs, setSelectedProfs] = useState([]);
  const [assignMsg, setAssignMsg] = useState(null);
  const [reviewFilter, setReviewFilter] = useState('');
  const [reviewMsg, setReviewMsg] = useState(null);

  const [form, setForm] = useState(emptyForm);
  const [formError, setFormError] = useState(null);
  const [success, setSuccess] = useState(null);
  const [sending, setSending] = useState(false);

  async function load() {
    try {
      const [degrees, subjects, reviews, professors] = await Promise.all([
        getDegrees(), getSubjects({ limit: 1000 }), getReviews({ limit: 1000 }), getProfessors(),
      ]);
      setData({ degrees, subjects, reviews, professors });
      setStats(calculateStats(degrees, subjects, reviews));
      setError(null);
    } catch (err) {
      setError(err.message);
    }
  }

  useEffect(() => { load(); }, []);

  const degreeName = (id) => data.degrees.find((d) => d.id === id)?.name ?? '—';
  const subjectName = (id) => data.subjects.find((x) => x.id === id)?.name ?? '—';

  async function handleAssign() {
    setAssignMsg(null);
    try {
      await assignProfessors(assigning.id, selectedProfs);
      setAssignMsg(`Docentes de «${assigning.name}» actualizados.`);
      setAssigning(null);
    } catch (err) {
      setAssignMsg(err.message);
    }
  }

  async function handleDeleteReview(r) {
    if (!window.confirm('¿Borrar esta reseña? Esta acción no se puede deshacer.')) return;
    setReviewMsg(null);
    try {
      await deleteReview(r.id);
      setReviewMsg('Reseña borrada.');
      await load();
    } catch (err) {
      setReviewMsg(err.message);
    }
  }

  function handleChange(e) {
    setForm({ ...form, [e.target.name]: e.target.value });
  }

  async function handleSubmit(e) {
    e.preventDefault();
    setFormError(null);
    setSuccess(null);

    if (form.password.length < 8) {
      setFormError('La contraseña debe tener al menos 8 caracteres');
      return;
    }

    setSending(true);
    try {
      const newAdmin = await createStaff(form);
      setSuccess(`Administrador creado: ${newAdmin.name} ${newAdmin.surname} (${newAdmin.email})`);
      setForm(emptyForm);
    } catch (err) {
      setFormError(err.message);
    } finally {
      setSending(false);
    }
  }

  const cardStyle = { background: '#f8f9fa', borderRadius: '8px', padding: '15px', textAlign: 'center' };
  const numberStyle = { fontSize: '1.8em', fontWeight: 'bold', color: '#0056b3' };
  const inputStyle = { width: '100%', padding: '10px', marginBottom: '12px', boxSizing: 'border-box' };

  return (
    <div className="container">
      <h2>Panel de administración</h2>

      <div className="pestanas">
        {[['resumen', 'Resumen'], ['grados', 'Grados'], ['asignaturas', 'Asignaturas'], ['docentes', 'Docentes'], ['resenas', 'Reseñas'], ['admins', 'Administradores']].map(([key, label]) => (
          <button key={key} type="button" className={`pestana ${tab === key ? 'activa' : ''}`} onClick={() => setTab(key)}>{label}</button>
        ))}
      </div>

      {error && tab !== 'resumen' && <p className="error">No se pudieron cargar los datos: {error}</p>}

      {tab === 'grados' && (
        <AdminCrud
          singular="Grado" items={data.degrees} onChanged={load}
          onCreate={createDegree} onUpdate={updateDegree} onDelete={deleteDegree}
          fields={[
            { name: 'code', label: 'Código' }, { name: 'name', label: 'Nombre' },
            { name: 'department', label: 'Departamento' }, { name: 'duration_years', label: 'Duración (años)', type: 'number' },
          ]}
          columns={[
            { label: 'Código', render: (d) => d.code }, { label: 'Nombre', render: (d) => d.name },
            { label: 'Departamento', render: (d) => d.department }, { label: 'Años', render: (d) => d.duration_years },
          ]}
        />
      )}

      {tab === 'docentes' && (
        <AdminCrud
          singular="Docente" items={data.professors} onChanged={load}
          onCreate={createProfessor} onUpdate={updateProfessor} onDelete={deleteProfessor}
          fields={[
            { name: 'name', label: 'Nombre' }, { name: 'surname', label: 'Apellidos' },
            { name: 'email', label: 'Correo', type: 'email' }, { name: 'department', label: 'Departamento' },
          ]}
          columns={[
            { label: 'Nombre', render: (p) => `${p.name} ${p.surname}` },
            { label: 'Correo', render: (p) => p.email }, { label: 'Departamento', render: (p) => p.department },
          ]}
        />
      )}

      {tab === 'asignaturas' && (
        <>
          <AdminCrud
            singular="Asignatura" items={data.subjects} onChanged={load}
            onCreate={createSubject} onUpdate={updateSubject} onDelete={deleteSubject}
            fields={[
              { name: 'code', label: 'Código' }, { name: 'name', label: 'Nombre' },
              { name: 'academic_year', label: 'Curso', type: 'number' }, { name: 'semester', label: 'Cuatrimestre', type: 'number' },
              { name: 'ects', label: 'ECTS', type: 'number' },
              { name: 'degree_id', label: 'Grado', options: data.degrees.map((d) => ({ value: d.id, label: d.name })) },
            ]}
            columns={[
              { label: 'Código', render: (x) => x.code }, { label: 'Nombre', render: (x) => x.name },
              { label: 'Grado', render: (x) => degreeName(x.degree_id) },
              { label: 'Curso', render: (x) => `${x.academic_year}º` }, { label: 'Cuat.', render: (x) => `${x.semester}º` },
              { label: 'ECTS', render: (x) => x.ects },
            ]}
            rowActions={(x) => (
              <button type="button" className="btn-secundario" onClick={() => { setAssigning(x); setSelectedProfs([]); setAssignMsg(null); }}>
                Docentes
              </button>
            )}
          />
          {assignMsg && <p className="exito">{assignMsg}</p>}
          {assigning && (
            <div className="formulario-resena" style={{ marginTop: '20px' }}>
              <h3>Docentes de «{assigning.name}»</h3>
              <p className="contador">Marca los docentes que imparten la asignatura. Esta acción sustituye la lista actual.</p>
              {data.professors.length === 0 && <p>Aún no hay docentes: créalos en la pestaña Docentes.</p>}
              <div className="lista-checks">
                {data.professors.map((p) => (
                  <label key={p.id}>
                    <input
                      type="checkbox" checked={selectedProfs.includes(p.id)}
                      onChange={(e) => setSelectedProfs((prev) => (e.target.checked ? [...prev, p.id] : prev.filter((id) => id !== p.id)))}
                    /> {p.name} {p.surname}
                  </label>
                ))}
              </div>
              <div className="acciones">
                <button type="button" className="btn-enviar" onClick={handleAssign}>Guardar docentes</button>
                <button type="button" className="btn-secundario" onClick={() => setAssigning(null)}>Cancelar</button>
              </div>
            </div>
          )}
        </>
      )}

      {tab === 'resenas' && (
        <div>
          <label className="campo" style={{ maxWidth: '320px' }}>
            Filtrar por asignatura
            <select value={reviewFilter} onChange={(e) => setReviewFilter(e.target.value)}>
              <option value="">Todas</option>
              {data.subjects.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
            </select>
          </label>
          {reviewMsg && <p className="exito">{reviewMsg}</p>}
          <div style={{ overflowX: 'auto' }}>
            <table className="tabla">
              <thead><tr><th>Asignatura</th><th>Nota</th><th>Comentario</th><th>Anónima</th><th>Acciones</th></tr></thead>
              <tbody>
                {data.reviews.filter((r) => !reviewFilter || r.subject_id === reviewFilter).map((r) => (
                  <tr key={r.id}>
                    <td>{subjectName(r.subject_id)}</td>
                    <td>★ {r.general_rating}/5</td>
                    <td>{r.comments}</td>
                    <td>{r.is_anonymous ? 'Sí' : 'No'}</td>
                    <td>
                      <div className="acciones">
                        <Link to={`/resenas/${r.subject_id}`} className="btn-secundario">Ver / editar</Link>
                        <button type="button" className="btn-peligro" onClick={() => handleDeleteReview(r)}>Borrar</button>
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {tab === 'resumen' && (<>
      <h3>Estadísticas</h3>
      {error && <p className="error">No se pudieron cargar las estadísticas: {error}</p>}
      {!stats && !error && <p>Cargando estadísticas…</p>}

      {stats && (
        <>
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(140px, 1fr))', gap: '15px' }}>
            <div style={cardStyle}><div style={numberStyle}>{stats.reviews}</div>Reseñas</div>
            <div style={cardStyle}><div style={numberStyle}>★ {stats.average}</div>Nota media</div>
            <div style={cardStyle}><div style={numberStyle}>{stats.anonymous}</div>Anónimas</div>
            <div style={cardStyle}><div style={numberStyle}>{stats.subjects}</div>Asignaturas</div>
            <div style={cardStyle}><div style={numberStyle}>{stats.degrees}</div>Grados</div>
          </div>

          <h3 style={{ marginTop: '30px' }}>Reseñas por asignatura</h3>
          <table style={{ width: '100%', borderCollapse: 'collapse' }}>
            <thead>
              <tr style={{ textAlign: 'left', borderBottom: '2px solid #ddd' }}>
                <th style={{ padding: '8px' }}>Asignatura</th>
                <th style={{ padding: '8px' }}>Reseñas</th>
                <th style={{ padding: '8px' }}>Nota media</th>
              </tr>
            </thead>
            <tbody>
              {stats.bySubject.map((row) => (
                <tr key={row.id} style={{ borderBottom: '1px solid #eee' }}>
                  <td style={{ padding: '8px' }}><Link to={`/resenas/${row.id}`}>{row.name}</Link></td>
                  <td style={{ padding: '8px' }}>{row.count}</td>
                  <td style={{ padding: '8px' }}>{row.average === '—' ? '—' : `★ ${row.average}`}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </>
      )}

      </>)}

      {tab === 'admins' && (
      <form onSubmit={handleSubmit} className="formulario-resena">
        <h3>Crear nuevo administrador</h3>

        <label htmlFor="name">Nombre</label>
        <input id="name" name="name" value={form.name} onChange={handleChange} required style={inputStyle} />

        <label htmlFor="surname">Apellidos</label>
        <input id="surname" name="surname" value={form.surname} onChange={handleChange} required style={inputStyle} />

        <label htmlFor="email">Correo</label>
        <input id="email" name="email" type="email" value={form.email} onChange={handleChange} required style={inputStyle} />

        <label htmlFor="date_of_birth">Fecha de nacimiento</label>
        <input id="date_of_birth" name="date_of_birth" type="date" value={form.date_of_birth} onChange={handleChange} required style={inputStyle} />

        <label htmlFor="password">Contraseña (mínimo 8 caracteres)</label>
        <input id="password" name="password" type="password" value={form.password} onChange={handleChange} required style={inputStyle} />

        {formError && <p className="error">{formError}</p>}

        <button type="submit" className="btn-enviar" disabled={sending}>
          {sending ? 'Creando…' : 'Crear administrador'}
        </button>

        {success && <p className="exito">{success}</p>}
      </form>
      )}
    </div>
  );
}