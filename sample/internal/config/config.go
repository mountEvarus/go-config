package config

import "os"

// The arch check allows os.Getenv only here, so this file doubles as the
// fixture proving that exemption still works.
type Config struct{ DatabaseURL string }

func Load() Config {
	return Config{DatabaseURL: os.Getenv("DATABASE_URL")}
}
