###########
# Stage 1 #
# Frontend#
###########

FROM node:lts-alpine AS frontend-builder

WORKDIR /app
COPY frontend/package*.json ./
RUN npm install
COPY frontend/ .
RUN npm run build

##########
# Stage 2#
#  Final  #
##########

FROM python:3.11.18-slim-bookworm@sha256:a83ba18aef0f865b1a4a611c2cf460fe446f2795673bbb9fe43be570439e3b39

LABEL maintainer="John Adams"
LABEL version="1.9.2"

# Install system dependencies: nginx, supervisord, db clients, netcat. The
# upgrade pulls Debian security fixes newer than the base image (the scan
# fails on fixable ones).
RUN apt-get update && apt-get upgrade -y && apt-get install -y --no-install-recommends \
    gcc \
    netcat-openbsd \
    postgresql-client \
    default-mysql-client \
    default-libmysqlclient-dev \
    pkg-config \
    nginx \
    supervisor \
    && rm -rf /var/lib/apt/lists/*

# Create app user
RUN mkdir -p /home/app
RUN addgroup --system app && adduser --system --group app

# App directories
ENV HOME=/home/app
ENV APP_HOME=/home/app/web
RUN mkdir -p $APP_HOME/staticfiles $APP_HOME/mediafiles $APP_HOME/data
WORKDIR $APP_HOME

# Copy logos into staticfiles
COPY backend/logos/favicon.ico $APP_HOME/staticfiles/favicon.ico
COPY backend/logos/logov2.png $APP_HOME/staticfiles/logov2.png

# Install Python dependencies
COPY backend/requirements.txt .
# setuptools is upgraded because the base image's copy vendors vulnerable
# wheel and jaraco.context (the scan fails on them).
RUN pip install --upgrade pip setuptools && pip install --no-cache-dir -r requirements.txt

# Copy built frontend from stage 1
COPY --from=frontend-builder /app/dist /app/frontend/dist

# Copy nginx config
COPY nginx/nginx.conf /etc/nginx/sites-available/lenoreshop
RUN ln -sf /etc/nginx/sites-available/lenoreshop /etc/nginx/sites-enabled/lenoreshop \
    && rm -f /etc/nginx/sites-enabled/default

# Copy backend source
COPY backend/ $APP_HOME

# Copy and configure entrypoint
COPY backend/entrypoint.sh $APP_HOME/entrypoint.sh
RUN sed -i 's/\r$//g' $APP_HOME/entrypoint.sh \
    && chmod +x $APP_HOME/entrypoint.sh

# Own app files
RUN chown -R app:app $APP_HOME

EXPOSE 80

ENTRYPOINT ["/home/app/web/entrypoint.sh"]
