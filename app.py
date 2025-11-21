# app.py
from flask import Flask, jsonify

app = Flask(__name__)

@app.get("/")
def home():
    return "<h2>✅ App successfully deployed on OpenShift!</h2><p>Welcome to your Python service.</p>"

@app.get("/healthz")
def healthz():
    return jsonify(status="ok"), 200

