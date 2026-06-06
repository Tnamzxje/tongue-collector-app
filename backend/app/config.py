from functools import lru_cache
from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=(".env", "../.env"),
        env_file_encoding="utf-8",
        extra="ignore",
    )

    app_name: str = "TongueCollect API"
    app_env: str = "development"
    app_version: str = "0.1.0"
    auth_token_secret: str | None = None
    auth_token_expire_minutes: int = 480

    database_url: str | None = None

    storage_backend: str = "local"
    local_storage_path: Path = Path("storage")

    google_drive_enabled: bool = False
    google_drive_auth_mode: str = "service_account"
    google_drive_folder_id: str = ""
    google_service_account_file: Path | None = None
    google_oauth_client_secret_file: Path | None = None
    google_oauth_token_file: Path = Path("secrets/google-drive-token.json")
    google_oauth_redirect_uri: str = "http://127.0.0.1:8000/google-drive/oauth2callback"

    @property
    def resolved_local_storage_path(self) -> Path:
        if self.local_storage_path.is_absolute():
            return self.local_storage_path
        backend_dir = Path(__file__).resolve().parents[1]
        return backend_dir / self.local_storage_path

    @property
    def resolved_google_service_account_file(self) -> Path | None:
        if self.google_service_account_file is None:
            return None
        if self.google_service_account_file.is_absolute():
            return self.google_service_account_file
        backend_dir = Path(__file__).resolve().parents[1]
        return backend_dir / self.google_service_account_file

    @property
    def resolved_google_oauth_client_secret_file(self) -> Path | None:
        if self.google_oauth_client_secret_file is None:
            return None
        if self.google_oauth_client_secret_file.is_absolute():
            return self.google_oauth_client_secret_file
        backend_dir = Path(__file__).resolve().parents[1]
        return backend_dir / self.google_oauth_client_secret_file

    @property
    def resolved_google_oauth_token_file(self) -> Path:
        if self.google_oauth_token_file.is_absolute():
            return self.google_oauth_token_file
        backend_dir = Path(__file__).resolve().parents[1]
        return backend_dir / self.google_oauth_token_file


@lru_cache
def get_settings() -> Settings:
    return Settings()
