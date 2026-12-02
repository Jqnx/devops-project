# Docker image for the documentation site.
FROM nginx:alpine
COPY site/ /usr/share/nginx/html/
