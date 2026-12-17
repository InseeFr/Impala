### BUILD STEP ###

FROM node:26.15.0 AS builder

WORKDIR /impala

COPY ./ ./

# pnpm aligne sur la version de la CI, declaree dans l'action setup-front du
# commons : sans epinglage, le build d'image suivrait la derniere version
# publiee et pourrait casser sans qu'aucun fichier du depot n'ait bouge.
# `--frozen-lockfile` : l'image resout exactement ce que la CI a valide, ou elle
# echoue — plutot que de deriver en silence.
RUN npm i -g pnpm@12.27.0 \
    && pnpm install --frozen-lockfile \
    && pnpm build:static

### EXECUTION STEP ###

FROM nginx/nginx-unprivileged:1.31.11-alpine

# SPARQL endpoint, overridable at runtime (docker run -e RDF4J_API_URI=...)
# Endpoint SPARQL, surchargeable au demarrage du conteneur
ENV RDF4J_API_URI=https://api-rmes-cache.insee.fr/sparql

# Non root user (deja provisionne par l'image nginx-unprivileged)

# Rewrite rules. Installed as a template: the nginx entrypoint substitutes
# ${RDF4J_API_URI} at startup, then writes the result to conf.d/default.conf.
# Regles de reecriture, avec substitution de ${RDF4J_API_URI} au demarrage
COPY nginx.conf.template /etc/nginx/templates/default.conf.template

COPY --chmod=755 sparql-csp.envsh /docker-entrypoint.d/05-sparql-csp.envsh

# Add build to nginx root webapp
COPY --from=builder --chown=101:101 /impala/build/ /usr/share/nginx/html/

USER 101

EXPOSE 8080

# vite-envs.sh (genere au build) reecrit sparql/index.html avec les VITE_* de
# l'environnement du conteneur, puis l'entrypoint d'origine de l'image prend la
# main : il substitue ${RDF4J_API_URI} dans le template nginx avant de lancer
# nginx. `exec` garde nginx en PID 1 pour qu'il recoive le SIGTERM de `docker stop`.
RUN chmod 755 /usr/share/nginx/html/sparql/vite-envs.sh
ENTRYPOINT ["sh", "-c", "/usr/share/nginx/html/sparql/vite-envs.sh && exec /docker-entrypoint.sh nginx -g 'daemon off;'"]
