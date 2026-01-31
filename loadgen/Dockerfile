FROM alpine:3.19

RUN apk add --no-cache curl bash bc

WORKDIR /app
COPY loadgen.sh .
RUN chmod +x loadgen.sh

CMD ["./loadgen.sh"]
