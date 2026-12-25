import os

DATABASE_URL = os.environ.get("DATABASE_URL", "postgresql://sfl:sfl@db:5432/sfl")
API_TOKEN = os.environ["API_TOKEN"]
MEDIA_DIR = os.environ.get("MEDIA_DIR", "/data/media")

# Any OpenAI-compatible endpoint. The default is the local claude shim on the host.
LLM_BASE_URL = os.environ.get("LLM_BASE_URL", "http://host.docker.internal:8787/v1")
LLM_API_KEY = os.environ.get("LLM_API_KEY", "")
LLM_MODEL_CARD = os.environ.get("LLM_MODEL_CARD", "sonnet")
LLM_MODEL_VISION = os.environ.get("LLM_MODEL_VISION", "haiku")

WHISPER_MODEL = os.environ.get("WHISPER_MODEL", "small")
EMBED_MODEL = os.environ.get("EMBED_MODEL", "sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")

# Netscape-format cookie files exported from a secondary account. Optional.
IG_COOKIES = os.environ.get("IG_COOKIES", "/secrets/instagram_cookies.txt")
X_COOKIES = os.environ.get("X_COOKIES", "/secrets/x_cookies.txt")
IG_DAILY_CAP = int(os.environ.get("IG_DAILY_CAP", "30"))
IG_PAUSE_HOURS = int(os.environ.get("IG_PAUSE_HOURS", "24"))

TZ_NAME = os.environ.get("TZ_NAME", "Asia/Kolkata")
# Shown by the app ("home-server answered in 42 ms"); inside Docker the host name is a random id.
SERVER_NAME = os.environ.get("SERVER_NAME") or "home-server"
WORKER_THREADS = int(os.environ.get("WORKER_THREADS", "2"))
MAX_ATTEMPTS = 3
