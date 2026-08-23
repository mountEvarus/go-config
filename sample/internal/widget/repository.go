package widget

import (
	"context"
	"database/sql"
	"errors"
)

var ErrNotFound = errors.New("widget not found")

type Widget struct {
	ID   int64
	Name string
}

type Repository struct{ db *sql.DB }

func NewRepository(db *sql.DB) *Repository { return &Repository{db: db} }

func (r *Repository) Get(ctx context.Context, id int64) (Widget, error) {
	var w Widget
	err := r.db.QueryRowContext(ctx, "SELECT id, name FROM widgets WHERE id = $1", id).
		Scan(&w.ID, &w.Name)
	return w, err
}
