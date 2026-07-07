from pydantic_settings import BaseSettings


class Settings(BaseSettings):
    postgres_db: str = "superpathway_v2"
    postgres_user: str = "spuser"
    postgres_password: str = "changeme"
    postgres_host: str = "db"
    postgres_port: int = 5432

    admin_email: str = "admin@aol.com"
    admin_password: str = "password"
    secret_key: str = "change-this-in-production"

    reactome_data_path: str = "/data/reactome"
    upload_dir: str = "/tmp/uploads"
    # Cache for NCBI-recomputed GEO RNA-seq counts + gene annotation tables.
    # The annotation file is large and genome-global, so caching avoids
    # re-downloading it on every GEO import.
    geo_cache_dir: str = "/tmp/geo_cache"
    # Bundled demo datasets (count matrix + sample info + manifest.json). Kept
    # OUT of the repo (gitignored / mounted volume) so private/embargoed data is
    # never committed; the "Load demo" button is simply hidden when absent.
    demo_data_dir: str = "/data/demo"

    @property
    def database_url(self) -> str:
        return (
            f"postgresql+asyncpg://{self.postgres_user}:{self.postgres_password}"
            f"@{self.postgres_host}:{self.postgres_port}/{self.postgres_db}"
        )

    model_config = {"env_file": ".env", "extra": "ignore"}


settings = Settings()
