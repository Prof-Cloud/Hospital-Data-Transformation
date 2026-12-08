FROM python:3.12-slim

WORKDIR /app
RUN pip install --no-cache-dir boto3
COPY listener.py .

# Run as a normal user, not root.
RUN useradd --create-home app
USER app

CMD ["python", "listener.py"]
