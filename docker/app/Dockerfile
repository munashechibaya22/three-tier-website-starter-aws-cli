FROM python:3.9-slim

WORKDIR /app

RUN pip install fastapi uvicorn psutil psycopg2-binary

COPY app.py .

EXPOSE 8000

CMD ["uvicorn", "app:app", "--host", "0.0.0.0", "--port", "8000"]