FROM python:3.12-slim
WORKDIR /app
RUN pip install --no-cache-dir 'Flask>=3.1.2,<4' 'gunicorn>=23,<27' 'psycopg[binary]>=3.2.10,<4'
COPY app.py .
ENV PYTHONDONTWRITEBYTECODE=1 HOME=/tmp
USER 65532:65532
EXPOSE 8000
CMD ["gunicorn","--bind=0.0.0.0:8000","--workers=1","--threads=6","--timeout=60","app:app"]
