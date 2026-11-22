FROM httpd:2.4-bookworm
RUN sed -i -e 's/^#LoadModule proxy_module/LoadModule proxy_module/' \
           -e 's/^#LoadModule proxy_fcgi_module/LoadModule proxy_fcgi_module/' \
           -e 's/^#LoadModule rewrite_module/LoadModule rewrite_module/' \
           -e 's/^#LoadModule headers_module/LoadModule headers_module/' \
           -e 's/^#LoadModule ssl_module/LoadModule ssl_module/' \
           -e 's/^#LoadModule socache_shmcb_module/LoadModule socache_shmcb_module/' \
           /usr/local/apache2/conf/httpd.conf \
 && printf '\nInclude conf/extra/aegismaint.conf\n' >> /usr/local/apache2/conf/httpd.conf
COPY docker/apache/aegismaint.conf /usr/local/apache2/conf/extra/aegismaint.conf
