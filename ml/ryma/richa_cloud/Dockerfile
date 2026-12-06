# Richa's reading room in the cloud (a free Hugging Face Docker Space, CPU): the same server as on the PC.
FROM python:3.12-slim
RUN useradd -m -u 1000 user
USER user
ENV HOME=/home/user PATH=/home/user/.local/bin:$PATH PYTHONUNBUFFERED=1 RICHA_HOST=0.0.0.0 PORT=7860 RICHA_DATA=/tmp/richa_data
WORKDIR /home/user/app
COPY --chown=user requirements.txt .
RUN pip install --no-cache-dir --user torch torchvision --index-url https://download.pytorch.org/whl/cpu \
 && pip install --no-cache-dir --user -r requirements.txt
COPY --chown=user . .
EXPOSE 7860
CMD ["python", "richa_server.py"]
