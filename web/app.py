from flask import Flask, jsonify
import mysql.connector
from mysql.connector import pooling
import os
import time
import logging

app = Flask(__name__)

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

def get_secret(secret_name, file_env_var, env_var):
    secret_file = os.getenv(file_env_var)
    if secret_file:
        try:
            with open(secret_file, 'r', encoding='utf-8') as handle:
                secret_value = handle.read().strip()
        except OSError as exc:
            raise RuntimeError(
                f'Unable to read {secret_name} from file {secret_file}: {exc}'
            ) from exc
        if secret_value:
            return secret_value
        raise RuntimeError(f'Secret file is empty for {secret_name}: {secret_file}')

    secret_value = os.getenv(env_var)
    if secret_value:
        return secret_value

    raise RuntimeError(
        f'Missing {secret_name}. Set {file_env_var} or {env_var}.'
    )

connection_pool = None
 
def init_db_pool():
    global connection_pool
    try:
        db_config = {
            'host': os.getenv('DB_HOST', 'db'),
            'user': os.getenv('DB_USER', 'appuser'),
            'password': get_secret('database password', 'DB_PASSWORD_FILE', 'DB_PASSWORD'),
            'database': os.getenv('DB_NAME', 'appdb'),
            'pool_name': 'mypool',
            'pool_size': 5
        }
    except RuntimeError as exc:
        logger.error(f'Database configuration error: {exc}')
        return False

    max_retries = 5
    for i in range(max_retries):
        try:
            connection_pool = pooling.MySQLConnectionPool(**db_config)
            logger.info('Database connection pool initialized')
            return True
        except Exception as e:
            logger.warning(f'DB connection attempt {i+1}/{max_retries} failed: {e}')
            time.sleep(5)
    logger.error('Failed to initialize database pool')
    return False


def ensure_db_pool():
    if connection_pool:
        return True
    logger.info('DB pool unavailable, attempting re-initialization')
    return init_db_pool()

def get_db_connection():
    if not ensure_db_pool():
        raise RuntimeError('Database pool is not initialized')
    return connection_pool.get_connection()

@app.after_request
def add_security_headers(response):
    response.headers['X-Content-Type-Options'] = 'nosniff'
    response.headers['X-Frame-Options'] = 'DENY'
    response.headers['X-XSS-Protection'] = '1; mode=block'
    return response

@app.route('/')
def index():
    return jsonify({
        'message': 'Multi-Container Flask + MySQL App',
        'status': 'running'
    })

@app.route('/health')
def health():
    if not ensure_db_pool():
        return jsonify({'database': 'disconnected', 'status': 'unhealthy'}), 503
    conn = None
    cursor = None
    try:
        conn = get_db_connection()
        conn.ping(reconnect=True, attempts=3, delay=2)
        cursor = conn.cursor()
        cursor.execute('SELECT 1')
        cursor.fetchone()
        return jsonify({'database': 'connected', 'status': 'healthy'})
    except Exception as e:
        logger.error(f'Health check failed: {e}')
        return jsonify({'database': 'disconnected', 'status': 'unhealthy'}), 503
    finally:
        if cursor is not None:
            cursor.close()
        if conn is not None:
            conn.close()

@app.route('/users')
def users():
    conn = None
    cursor = None
    try:
        conn = get_db_connection()
        conn.ping(reconnect=True, attempts=3, delay=2)
        cursor = conn.cursor(dictionary=True)
        cursor.execute('SELECT id, name, email FROM users')
        results = cursor.fetchall()
        return jsonify(results)
    except Exception as e:
        logger.error(f'Error fetching users: {e}')
        return jsonify({'error': 'Internal server error'}), 500
    finally:
        if cursor is not None:
            cursor.close()
        if conn is not None:
            conn.close()

if __name__ == '__main__':
    init_db_pool()
    app.run(host='0.0.0.0', port=5000)
