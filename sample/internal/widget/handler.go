package widget

import (
	"net/http"

	"example.com/sample/internal/respond"
)

type Handler struct{ svc *Service }

func NewHandler(svc *Service) *Handler { return &Handler{svc: svc} }

func (h *Handler) Get(w http.ResponseWriter, r *http.Request) {
	id, ok := respond.PathInt64(w, r, "id")
	if !ok {
		return
	}

	widget, err := h.svc.Get(r.Context(), id)
	if err != nil {
		respond.Error(w, http.StatusInternalServerError, "could not load widget")
		return
	}

	respond.JSON(w, http.StatusOK, widget)
}
