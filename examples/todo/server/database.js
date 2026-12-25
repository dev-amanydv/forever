import pg from 'pg'

const pool = new pg.Pool({
  connectionString: process.env.DATABASE_URL ?? 'postgresql://todo:example@127.0.0.1:5433/todo',
})

pool.on('error', (error) => console.error('Lost a database connection:', error.message))

export async function createTable() {
  await pool.query(`
    CREATE TABLE IF NOT EXISTS todos (
      id serial PRIMARY KEY,
      title text NOT NULL,
      done boolean NOT NULL DEFAULT false
    )
  `)
}

export async function listTodos() {
  const { rows } = await pool.query('SELECT id, title, done FROM todos ORDER BY id')
  return rows
}

export async function addTodo(title) {
  const { rows } = await pool.query(
    'INSERT INTO todos (title) VALUES ($1) RETURNING id, title, done',
    [title],
  )
  return rows[0]
}

export async function setDone(id, done) {
  const { rows } = await pool.query(
    'UPDATE todos SET done = $1 WHERE id = $2 RETURNING id, title, done',
    [done, id],
  )
  return rows[0]
}

export async function deleteTodo(id) {
  const { rowCount } = await pool.query('DELETE FROM todos WHERE id = $1', [id])
  return rowCount === 1
}
