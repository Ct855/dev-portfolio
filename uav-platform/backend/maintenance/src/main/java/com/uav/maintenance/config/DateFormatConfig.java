package com.uav.maintenance.config;

import com.fasterxml.jackson.core.JsonParser;
import com.fasterxml.jackson.databind.DeserializationContext;
import com.fasterxml.jackson.databind.JsonDeserializer;
import org.springframework.boot.autoconfigure.jackson.Jackson2ObjectMapperBuilderCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.io.IOException;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.List;

/** 日期兼容：yyyy-MM-dd、yyyy-M-d、yyyy/M/d、yyyy.M.d 都接受 */
@Configuration
public class DateFormatConfig {

    private static final List<DateTimeFormatter> FORMATS = List.of(
            DateTimeFormatter.ISO_LOCAL_DATE,
            DateTimeFormatter.ofPattern("yyyy-M-d"),
            DateTimeFormatter.ofPattern("yyyy/M/d"),
            DateTimeFormatter.ofPattern("yyyy.M.d"));

    @Bean
    public Jackson2ObjectMapperBuilderCustomizer lenientLocalDate() {
        return (builder) -> builder.deserializerByType(LocalDate.class, new LenientLocalDateDeserializer());
    }

    /** 宽松日期反序列化器 */
    static class LenientLocalDateDeserializer extends JsonDeserializer<LocalDate> {
        @Override
        public LocalDate deserialize(JsonParser p, DeserializationContext ctx) throws IOException {
            String text = p.getText() == null ? "" : p.getText().trim();
            if (text.isEmpty()) return null;
            for (DateTimeFormatter f : FORMATS) {
                try {
                    return LocalDate.parse(text, f);
                } catch (RuntimeException ignored) {
                    // 换下一种格式
                }
            }
            throw new IOException("日期格式不正确：" + text + "（示例 2027-01-22）");
        }
    }
}
