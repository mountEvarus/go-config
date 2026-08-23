package widget

import (
	"context"
	"database/sql"
	"errors"
	"log/slog"
)

type Service struct{ repo *Repository }

func NewService(repo *Repository) *Service { return &Service{repo: repo} }

func (s *Service) Get(ctx context.Context, id int64) (Widget, error) {
	widget, err := s.repo.Get(ctx, id)
	if errors.Is(err, sql.ErrNoRows) {
		return Widget{}, ErrNotFound
	}
	if err != nil {
		slog.ErrorContext(ctx, "load widget", "id", id, "err", err)
		return Widget{}, err
	}
	return widget, nil
}
