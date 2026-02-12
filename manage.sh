#!/bin/bash

# Multi-Container Application Management Script

case "$1" in
  build)
    docker-compose build
    ;;
  up|start)
    docker-compose up -d
    echo "Waiting for services to be healthy..."
    sleep 15
    docker-compose ps
    ;;
  down|stop)
    docker-compose down
    ;;
  logs)
    docker-compose logs -f
    ;;
  test)
    ./test.sh
    ;;
  clean)
    docker-compose down --volumes --rmi local
    echo "Cleanup complete"
    ;;
  restart)
    docker-compose restart
    ;;
  *)
    echo "Usage: $0 {build|up|down|logs|test|clean|restart}"
    echo ""
    echo "Commands:"
    echo "  build    - Build containers"
    echo "  up       - Start services"
    echo "  down     - Stop services"
    echo "  logs     - View logs"
    echo "  test     - Run tests"
    echo "  clean    - Remove all containers and volumes"
    echo "  restart  - Restart services"
    exit 1
    ;;
esac
